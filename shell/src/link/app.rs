//! The link as the screen reaches it: Tauri commands and events on each side.
//!
//! On the Mac: `phone_offer` makes a pairing code, `phones` lists paired phones, `phone_forget`
//! unpairs one; every change comes as a `phones` event. On the phone: `link_state` and the
//! `link-state` event say where the link stands, `link_pair` pairs with a scanned code,
//! `link_forget` and `link_retry` do what they say.

use super::Reach;
use std::sync::Arc;
use tauri::{AppHandle, Emitter, Manager, State};
use tokio::sync::watch;

type Startup<T> = Option<Result<T, String>>;

/// The link once it has started; a command sent while it starts waits for it.
pub struct Link<T>(watch::Receiver<Startup<T>>);

impl<T: Clone> Link<T> {
    async fn get(&self) -> Result<T, String> {
        let mut startup = self.0.clone();
        let settled = startup
            .wait_for(Option::is_some)
            .await
            .map_err(|_closed| "the phone link never started".to_string())?;
        settled.clone().expect("waited for Some")
    }

    /// Manages the link and starts it in the background; `start` reports how that went.
    fn spawn<F>(app: &AppHandle, start: impl FnOnce(AppHandle) -> F + Send + 'static)
    where
        T: Send + Sync + 'static,
        F: Future<Output = Result<T, String>> + Send,
    {
        let (report, startup) = watch::channel(None);
        app.manage(Link::<T>(startup));
        let app = app.clone();
        tauri::async_runtime::spawn(async move {
            let started = start(app).await;
            if let Err(error) = &started {
                crate::journal::problem(format!("link: {error}"));
            }
            let _ = report.send(Some(started));
        });
    }
}

#[cfg(desktop)]
pub mod mac {
    use super::*;
    use crate::engine::Engine;
    use crate::link::mac::{MacLink, OFFER_LIFETIME, PhoneInfo};
    use serde::Serialize;

    pub fn start(app: &AppHandle) {
        Link::<MacLink>::spawn(app, |app| async move {
            let dir = app
                .path()
                .app_data_dir()
                .map_err(|error| error.to_string())?;
            let engine_app = app.clone();
            let engine = Arc::new(move || engine_app.state::<Engine>().current());
            let changed = Arc::new(move |phones: Vec<PhoneInfo>| drop(app.emit("phones", phones)));
            MacLink::start(
                &dir,
                crate::link::device_name(),
                Reach::Everywhere,
                engine,
                changed,
            )
            .await
        });
    }

    /// A pairing code to show, as text and as a QR picture.
    #[derive(Serialize)]
    #[serde(rename_all = "camelCase")]
    pub struct PhoneOffer {
        code: String,
        svg: String,
        expires_in_seconds: u64,
    }

    /// A fresh pairing code for a phone to scan.
    #[tauri::command]
    pub async fn phone_offer(link: State<'_, Link<MacLink>>) -> Result<PhoneOffer, String> {
        let code = link.get().await?.offer().await.to_uri();
        let svg = qrcode::QrCode::with_error_correction_level(code.as_bytes(), qrcode::EcLevel::M)
            .map_err(|error| error.to_string())?
            .render::<qrcode::render::svg::Color>()
            .quiet_zone(false)
            .dark_color(qrcode::render::svg::Color("currentColor"))
            .light_color(qrcode::render::svg::Color("transparent"))
            .build();
        Ok(PhoneOffer {
            code,
            svg,
            expires_in_seconds: OFFER_LIFETIME.as_secs(),
        })
    }

    /// The paired phones.
    #[tauri::command]
    pub async fn phones(link: State<'_, Link<MacLink>>) -> Result<Vec<PhoneInfo>, String> {
        Ok(link.get().await?.phones())
    }

    /// Unpairs a phone.
    #[tauri::command]
    pub async fn phone_forget(link: State<'_, Link<MacLink>>, id: String) -> Result<(), String> {
        link.get().await?.forget(&id)
    }
}

pub mod phone {
    use super::*;
    use crate::link::phone::{LinkState, PhoneLink};

    pub fn start(app: &AppHandle) {
        Link::<PhoneLink>::spawn(app, |app| async move {
            let dir = app
                .path()
                .app_data_dir()
                .map_err(|error| error.to_string())?;
            let changed = Arc::new(move |state: LinkState| drop(app.emit("link-state", state)));
            PhoneLink::start(&dir, phone_name(), Reach::Everywhere, changed).await
        });
    }

    /// iOS only tells apps a generic name; the Mac lists the phone by it.
    fn phone_name() -> String {
        if cfg!(target_os = "ios") {
            "iPhone".into()
        } else {
            crate::link::device_name()
        }
    }

    /// Where the link stands now; later changes come as `link-state` events.
    #[tauri::command]
    pub async fn link_state(link: State<'_, Link<PhoneLink>>) -> Result<LinkState, String> {
        Ok(link.get().await?.state())
    }

    /// Pairs with the Mac in a scanned code.
    #[tauri::command]
    pub async fn link_pair(
        link: State<'_, Link<PhoneLink>>,
        code: String,
    ) -> Result<LinkState, String> {
        link.get().await?.pair(&code).await
    }

    /// Unpairs from the Mac.
    #[tauri::command]
    pub async fn link_forget(link: State<'_, Link<PhoneLink>>) -> Result<(), String> {
        link.get().await?.forget()
    }

    /// Tries to reach the Mac now instead of waiting for the next try.
    #[tauri::command]
    pub async fn link_retry(link: State<'_, Link<PhoneLink>>) -> Result<(), String> {
        link.get().await?.retry();
        Ok(())
    }
}

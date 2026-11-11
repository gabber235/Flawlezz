#[cfg(desktop)]
mod engine {
    use std::fs::OpenOptions;
    use std::io::Write;
    use std::sync::Mutex;
    use tauri::{AppHandle, Manager};
    use tauri_plugin_shell::process::{CommandChild, CommandEvent};
    use tauri_plugin_shell::ShellExt;

    pub struct Engine(pub Mutex<Option<CommandChild>>);

    /// Spawns the compiled TypeScript engine. Its stdin stays open for as long as this process lives.
    pub fn start(app: &AppHandle) -> tauri::Result<()> {
        let data = app.path().app_data_dir()?;
        std::fs::create_dir_all(&data)?;
        let log_path = data.join("engine.log");
        let (mut rx, child) = app
            .shell()
            .sidecar("engine")
            .map_err(|e| tauri::Error::Anyhow(e.into()))?
            .env("FLAWLEZZ_DATA", &data)
            .env("FLAWLEZZ_WATCH_STDIN", "1")
            .spawn()
            .map_err(|e| tauri::Error::Anyhow(e.into()))?;
        app.manage(Engine(Mutex::new(Some(child))));
        tauri::async_runtime::spawn(async move {
            let mut log = OpenOptions::new().create(true).append(true).open(log_path).ok();
            while let Some(event) = rx.recv().await {
                let line = match event {
                    CommandEvent::Stdout(b) | CommandEvent::Stderr(b) => String::from_utf8_lossy(&b).into_owned(),
                    CommandEvent::Terminated(p) => format!("engine terminated: {:?}\n", p.code),
                    CommandEvent::Error(e) => format!("engine error: {e}\n"),
                    _ => continue,
                };
                if let Some(f) = log.as_mut() {
                    let _ = f.write_all(line.as_bytes());
                }
            }
        });
        Ok(())
    }

    pub fn stop(app: &AppHandle) {
        if let Some(state) = app.try_state::<Engine>() {
            if let Some(child) = state.0.lock().unwrap().take() {
                let _ = child.kill();
            }
        }
    }
}

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    let mut builder = tauri::Builder::default();
    #[cfg(desktop)]
    {
        builder = builder.plugin(tauri_plugin_shell::init()).setup(|app| {
            engine::start(app.handle())?;
            Ok(())
        });
    }
    let app = builder.build(tauri::generate_context!()).expect("build app");
    app.run(|_app, _event| {
        #[cfg(desktop)]
        if let tauri::RunEvent::Exit = _event {
            engine::stop(_app);
        }
    });
}

# The look tests play the screen in WebKit (fearlezz.toml, check playwright), on Linux. Playwright
# downloads a browser built for Ubuntu, which NixOS cannot run, so on Linux it takes nixpkgs' own,
# without the browsers it does not use. Playwright runs only the browser build of its own version:
# the screen's @playwright/test stays on the version of nixpkgs' playwright-driver.
#
# That WebKit draws through EGL, which needs a graphics driver: NixOS has one in /run/opengl-driver,
# the Ubuntu runner none the Nix build finds, so WebKit closes every page it opens. Nixpkgs' mesa
# gives it one on every Linux.
#
# A Mac runs Playwright's own WebKit, so there this sets nothing.
{ pkgs, lib, ... }:

{
  env = lib.mkIf pkgs.stdenv.isLinux {
    PLAYWRIGHT_BROWSERS_PATH = "${pkgs.playwright-driver.browsers.override {
      withChromium = false;
      withChromiumHeadlessShell = false;
      withFirefox = false;
    }}";
    PLAYWRIGHT_SKIP_VALIDATE_HOST_REQUIREMENTS = "true";
    __EGL_VENDOR_LIBRARY_DIRS = "${pkgs.mesa}/share/glvnd/egl_vendor.d";
  };
}

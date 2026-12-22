// LibreWolf -> qutebrowser-style prefs
// Linked into the profile; restart LibreWolf to apply

// Allow chrome/userChrome.css / userContent.css
user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);

// Compact layout
user_pref("browser.compactmode.show", true);
user_pref("browser.uidensity", 1);

// Don't draw tabs in the titlebar (no CSD needed under sway)
user_pref("browser.tabs.inTitlebar", 0);

// Horizontal tab bar; no sidebar / Firefox View / tab manager button
user_pref("sidebar.verticalTabs", false);
user_pref("sidebar.revamp", false);
user_pref("browser.tabs.firefox-view", false);
user_pref("browser.tabs.tabmanager.enabled", false);
user_pref("browser.toolbars.bookmarks.visibility", "never");

// Don't close the window when closing the last tab
user_pref("browser.tabs.closeWindowWithLastTab", false);

// Leave new tab to Tridactyl (extension page, Tridactyl works there; not on about:blank)
// userContent.css blanks it to a plain background
user_pref("browser.newtabpage.enabled", true);
user_pref("browser.startup.page", 3); // Restore previous session on startup

// Show full URL in the urlbar (qutebrowser style)
user_pref("browser.urlbar.trimURLs", false);
user_pref("browser.urlbar.trimHttps", false);

// Don't clear anything on shutdown (stay logged in, keep history/cache/formdata)
// LibreWolf defaults to sanitizeOnShutdown=true; user_pref here overrides it on every start.
// Note: managed by user.js; changes in the settings page are reset on restart
user_pref("privacy.sanitize.sanitizeOnShutdown", false);
user_pref("privacy.clearOnShutdown_v2.cookiesAndStorage", false);

// Session restore also drops session cookies (no expiry) unless session data is saved.
// LibreWolf defaults browser.sessionstore.privacy_level to 2, which skips cookies.
user_pref("browser.sessionstore.privacy_level", 0);

// Don't show the top sites dropdown when focusing an empty urlbar
user_pref("browser.urlbar.suggest.topsites", false);
user_pref("browser.urlbar.suggest.trending", false);
user_pref("browser.urlbar.suggest.recentsearches", false);

// Alt doesn't show the menu bar
user_pref("ui.key.menuAccessKeyFocuses", false);

// Follow system light/dark (darkman switches via portal)
user_pref("layout.css.prefers-color-scheme.content-override", 2);
user_pref("extensions.activeThemeID", "default-theme@mozilla.org");

// No animations / fullscreen warnings
user_pref("ui.prefersReducedMotion", 1);
user_pref("full-screen-api.warning.timeout", 0);
user_pref("full-screen-api.transition-duration.enter", "0 0");
user_pref("full-screen-api.transition-duration.leave", "0 0");

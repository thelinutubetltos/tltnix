# Facebook and Messenger as apps in the menu: they open in their own window
# (app mode) with the browser picked at install time. Facebook makes no Linux
# app; the website is the full experience, including calls and notifications.
{
  lib,
  host,
  ...
}: let
  vars = import ../../hosts/${host}/variables.nix;
  browser = vars.browser or "firefox";
  # Chromium-based browsers can open a site as an app window.
  appCmd =
    {
      brave = "brave";
      vivaldi = "vivaldi";
      google-chrome = "google-chrome-stable";
      chromium = "chromium";
    }.${
      browser
    } or null;
  open = url:
    if appCmd != null
    then "${appCmd} --app=${url}"
    else
      {
        zen = "zen-beta";
        firefox = "firefox";
      }.${
        browser
      } or "xdg-open"
      + " --new-window ${url}";
  webApp = name: url: icon: comment: {
    inherit name comment icon;
    exec = open url;
    categories = ["Network" "Chat" "InstantMessaging"];
    terminal = false;
  };
in {
  xdg.desktopEntries = {
    facebook = webApp "Facebook" "https://www.facebook.com" "facebook" "Facebook in its own window";
    messenger = webApp "Messenger" "https://www.messenger.com" "FacebookMessenger-facebook.com" "Chat and video calls";
  };
}

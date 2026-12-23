# mpv (the default video player): decode video on the graphics chip
# (VA-API) instead of the processor. Much lighter on the battery; falls back
# to the processor for formats the chip can't do.
{...}: {
  xdg.configFile."mpv/mpv.conf".text = ''
    hwdec=vaapi,auto-safe
  '';
}

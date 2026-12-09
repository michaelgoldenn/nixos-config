# System-wide fonts available to all users and applications
{ pkgs, ... }:
{
  fonts = {
    enableDefaultPackages = true;
    packages = with pkgs; [
      # Adobe Source family
      source-sans # Source Sans 3
      source-serif # Source Serif 4
      source-code-pro
      source-han-sans # CJK companion to Source Sans

      # Google / general purpose
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-cjk-serif
      noto-fonts-color-emoji
      roboto
      roboto-mono
      roboto-slab
      open-sans
      lato
      inter
      montserrat
      fira-sans
      fira-code
      ibm-plex
      ubuntu-classic

      # Metric-compatible replacements for Microsoft / Apple fonts
      # (Arial, Times New Roman, Courier New, Calibri, Cambria, etc.)
      liberation_ttf
      carlito
      caladea
      corefonts # actual MS core web fonts (Arial, Verdana, Georgia, ...)
    ];
  };
}

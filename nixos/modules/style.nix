{...}: {
  warnings = [
    ''
      dotfiles.nixosModules.style is deprecated: it no longer configures Stylix.
      Import inputs.stylix.nixosModules.stylix and set stylix.* in your host
      configuration instead, then remove dotfiles.nixosModules.style.
    ''
  ];
}

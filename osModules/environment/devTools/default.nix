{
  pkgs,
  ...
}:
{
  environment.systemPackages = with pkgs; [
    bruno
    darcs
    mdcat
    asciidoctor-with-extensions
    svgo
  ];
}

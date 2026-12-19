{
  lib,
  config,
  ...
}:
{
  options.localDef.programs.openldap.enable = lib.mkEnableOption "openldap";

  config = lib.mkIf config.localDef.programs.openldap.enable {
    files.".ldaprc".text = ''
      BASE dc=idm,dc=fogbox,dc=uk
      URI ldaps://idm.fogbox.uk
      BINDDN cn=idm_admin,dc=idm,dc=fogbox,dc=uk
    '';
  };
}

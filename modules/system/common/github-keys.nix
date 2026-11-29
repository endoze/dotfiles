{ pkgs, lib, userConfig ? { }, ... }:

let
  githubUser = userConfig.username;
  publicKeysFile = builtins.readFile (pkgs.fetchurl {
    url = "https://github.com/${githubUser}.keys";
    sha256 = "rbp43CqC5Xsmuq+uljTI/ln3ZD0kaXPnCkRkezANt/c=";
  });
  publicKeys = lib.splitString "\n" (lib.removeSuffix "\n" publicKeysFile);
in
{
  users.users."${userConfig.username}" = {
    openssh.authorizedKeys.keys = publicKeys;
  };
}

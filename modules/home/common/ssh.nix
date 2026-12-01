# Adds home-manager's ssh options to ~/.ssh/config without taking the file
# over. The config stays a writable, unmanaged file that other tools can
# edit and that holds private host entries; this module only adds an
# Include line for a managed snippet. Other modules append options to the
# snippet through home.file.".ssh/config.d/home-manager.conf".text.
{ lib, ... }:

let
  snippet = ".ssh/config.d/home-manager.conf";
  includeLine = "Include ~/${snippet}";
in
{
  # Top-level ssh options, read before any Host block in ~/.ssh/config, so
  # they win over later settings. Hybrid post-quantum key exchange goes
  # first; Apple's ssh otherwise prefers classical ecdh-sha2-nistp256.
  home.file.${snippet}.text = ''
    KexAlgorithms ^mlkem768x25519-sha256,sntrup761x25519-sha512
  '';

  # Prepends the Include line to ~/.ssh/config when it is missing, creating
  # the file if needed. Rewrites in place so the file keeps its mode.
  home.activation.sshConfigInclude = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    cfg="$HOME/.ssh/config"
    line=${lib.escapeShellArg includeLine}
    if [[ -f "$cfg" ]] && grep -qxF "$line" "$cfg"; then
      :
    elif [[ -v DRY_RUN ]]; then
      echo "Would add '$line' to the top of $cfg"
    else
      if [[ -f "$cfg" ]]; then
        current=$(cat "$cfg")
      else
        current=""
        (umask 077 && touch "$cfg")
      fi
      # The Include must precede every Host block, or ssh scopes it to one.
      printf '%s\n\n%s\n' "$line" "$current" > "$cfg"
    fi
  '';
}

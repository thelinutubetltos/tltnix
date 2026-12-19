#!/bin/sh
# fastfetch "PC" line: the model if the maker set one, otherwise
# "Custom Built PC" with the motherboard (OEM fields left as placeholders).
d=/sys/class/dmi/id
read_dmi() { [ -r "$d/$1" ] && tr -d '\n' < "$d/$1"; }
is_placeholder() {
  case "$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')" in
    ""|*"to be filled"*|*"system product name"*|*"system manufacturer"*|*"default string"*|*"not applicable"*|*"not specified"*|*"type1productconfigid"*|"none"|"o.e.m."|"oem") return 0 ;;
  esac
  return 1
}
vendor=$(read_dmi sys_vendor)
name=$(read_dmi product_name)
if ! is_placeholder "$name"; then
  is_placeholder "$vendor" && vendor=""
  case "$name" in "$vendor"*) vendor="" ;; esac
  # Drop bracketed details, e.g. "Standard PC (Q35 + ICH9, 2009)".
  name=$(printf '%s' "$name" | sed 's/ *([^)]*)//g')
  echo "${vendor:+$vendor }$name"
  exit 0
fi
board="$(read_dmi board_vendor) $(read_dmi board_name)"
board=$(echo $board)
if is_placeholder "$board"; then
  echo "Custom Built PC"
else
  echo "Custom Built PC ($board)"
fi

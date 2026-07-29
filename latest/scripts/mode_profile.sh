#!/bin/bash

profile_key() {
	local mode="$1"
	local setting="$2"
	local mode_upper
	mode_upper="$(printf '%s' "$mode" | tr '[:lower:]' '[:upper:]')"
	printf 'GATEWAY_%s_%s' "$mode_upper" "$setting"
}

profile_has_setting() {
	local key
	key="$(profile_key "$1" "$2")"
	declare -p "$key" >/dev/null 2>&1
}

profile_value() {
	local key
	key="$(profile_key "$1" "$2")"
	printf '%s' "${!key-}"
}

required_profile_settings=(
	PROFILE_VERSION
	TWOFA_DEVICE
	TWOFA_TIMEOUT_ACTION
	TWOFA_EXIT_INTERVAL
	RELOGIN_AFTER_TWOFA_TIMEOUT
	AUTO_RESTART_TIME
	AUTO_LOGOFF_TIME
	TWS_COLD_RESTART
	TWS_ACCEPT_INCOMING
	READ_ONLY_API
	BYPASS_WARNING
	EXISTING_SESSION_DETECTED_ACTION
	ALLOW_BLIND_TRADING
	TIME_ZONE
	SAVE_TWS_SETTINGS
	CUSTOM_CONFIG
)

credentials_available() {
	local mode="$1"
	local user_var="TWS_USERID"
	local password_var="TWS_PASSWORD"
	if [[ "$mode" == "paper" ]]; then
		user_var="TWS_USERID_PAPER"
		password_var="TWS_PASSWORD_PAPER"
	fi
	local password_file_var="${password_var}_FILE"
	[[ -n "${!user_var:-}" ]] &&
		[[ -n "${!password_var:-}" || -n "${!password_file_var:-}" ]]
}

validate_mode() {
	local mode="$1"
	local setting
	local valid=1
	for setting in "${required_profile_settings[@]}"; do
		if ! profile_has_setting "$mode" "$setting"; then
			echo ".> ${mode} profile is missing $(profile_key "$mode" "$setting")" >&2
			valid=0
		fi
	done
	if ! credentials_available "$mode"; then
		echo ".> ${mode} profile has no usable IB credentials" >&2
		valid=0
	fi
	[[ "$valid" -eq 1 ]]
}

apply_mode_profile() {
	local mode="$1"
	local setting value
	for setting in "${required_profile_settings[@]:1}"; do
		value="$(profile_value "$mode" "$setting")"
		export "$setting=$value"
	done
}

select_mode_credentials() {
	local mode="$1"
	if [[ "$mode" == "live" ]]; then
		if [[ -n "${TWS_PASSWORD_FILE:-}" ]]; then
			unset TWS_PASSWORD
		else
			unset TWS_PASSWORD_FILE
		fi
	elif [[ "$mode" == "paper" ]]; then
		TWS_USERID="$TWS_USERID_PAPER"
		export TWS_USERID
		if [[ -n "${TWS_PASSWORD_PAPER_FILE:-}" ]]; then
			unset TWS_PASSWORD
			TWS_PASSWORD_FILE="$TWS_PASSWORD_PAPER_FILE"
			export TWS_PASSWORD_FILE
		else
			unset TWS_PASSWORD_FILE
			TWS_PASSWORD="$TWS_PASSWORD_PAPER"
			export TWS_PASSWORD
		fi
	fi
}

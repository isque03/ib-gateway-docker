#!/bin/bash
# shellcheck disable=SC2317
# Don't warn about unreachable commands in this file

set -Eeo pipefail

echo "*************************************************************************"
echo ".> Starting IBC/IB gateway"
echo "*************************************************************************"

# shellcheck disable=SC1091
source "${SCRIPT_PATH}/common.sh"
# shellcheck disable=SC1091
source "${SCRIPT_PATH}/mode_profile.sh"

stop_ibc() {
	echo ".> 😘 Received SIGINT or SIGTERM. Shutting down IB Gateway."

	#
	if pgrep x11vnc >/dev/null; then
		echo ".> Stopping x11vnc."
		pkill x11vnc
	fi
	#
	echo ".> Stopping Xvfb."
	pkill Xvfb
	#
	if [ -n "$SSH_TUNNEL" ]; then
		echo ".> Stopping ssh."
		pkill run_ssh.sh
		pkill ssh
		echo ".> Stopping socat."
		pkill run_socat.sh
		pkill socat
	else
		echo ".> Stopping socat."
		pkill run_socat.sh
		pkill socat
	fi
	# Set TERM
	echo ".> Stopping IBC."
	kill -SIGTERM "${pid[@]}"
	# Wait for exit
	wait "${pid[@]}"
	# All done.
	echo ".> Done... $?"
}

start_xvfb() {
	# start Xvfb
	echo ".> Starting Xvfb server"
	DISPLAY=:1
	export DISPLAY
	rm -f /tmp/.X1-lock
	Xvfb $DISPLAY -ac -screen 0 1024x768x16 &
}

start_vnc() {
	# wait for X11 socket to be ready
	wait_x_socket
	# start VNC server
	file_env 'VNC_SERVER_PASSWORD'
	if [ -n "$VNC_SERVER_PASSWORD" ]; then
		echo ".> Starting VNC server"
		x11vnc -ncache_cr -display $DISPLAY -forever -shared -bg -noipv6 \
			-passwd "$VNC_SERVER_PASSWORD" &
		unset_env 'VNC_SERVER_PASSWORD'
	else
		echo ".> VNC server disabled"
	fi
}

start_IBC() {
	echo ".> Starting IBC in ${TRADING_MODE} mode, with params:"
	echo ".>		Version: ${TWS_MAJOR_VRSN}"
	echo ".>		program: ${IBC_COMMAND:-gateway}"
	echo ".>		tws-path: ${TWS_PATH}"
	echo ".>		ibc-path: ${IBC_PATH}"
	echo ".>		ibc-init: ${IBC_INI}"
	echo ".>		tws-settings-path: ${TWS_SETTINGS_PATH:-$TWS_PATH}"
	echo ".>		on2fatimeout: ${TWOFA_TIMEOUT_ACTION}"
	# start IBC -g for gateway
	"${IBC_PATH}/scripts/ibcstart.sh" "${TWS_MAJOR_VRSN}" -g \
		"--tws-path=${TWS_PATH}" \
		"--ibc-path=${IBC_PATH}" "--ibc-ini=${IBC_INI}" \
		"--on2fatimeout=${TWOFA_TIMEOUT_ACTION}" \
		"--tws-settings-path=${TWS_SETTINGS_PATH:-}" &
	_p="$!"
	pid+=("$_p")
	export pid
	echo "$_p" >"/tmp/pid_${TRADING_MODE}"
}

start_process() {
	# set API and socat ports
	set_ports
	# apply settings
	apply_settings
	# forward ports, socat/ssh
	port_forwarding

	start_IBC
}

set_mode_paths() {
	local mode="$1"
	if [[ "$DUAL_MODE" == "yes" ]]; then
		IBC_INI="${_IBC_INI}_${mode}"
		TWS_SETTINGS_PATH="${_TWS_SETTINGS_PATH}_${mode}"
	else
		IBC_INI="$_IBC_INI"
		TWS_SETTINGS_PATH="$_ORIGINAL_TWS_SETTINGS_PATH"
	fi
	export IBC_INI TWS_SETTINGS_PATH
}

###############################################################################
#####		Validate profiles and start selected modes
###############################################################################

_IBC_INI="${IBC_INI}"
_ORIGINAL_TWS_SETTINGS_PATH="${TWS_SETTINGS_PATH:-}"
if [ -n "${TWS_SETTINGS_PATH:-}" ]; then
	_TWS_SETTINGS_PATH="${TWS_SETTINGS_PATH}"
else
	_TWS_SETTINGS_PATH="${TWS_PATH}"
fi
export _IBC_INI _ORIGINAL_TWS_SETTINGS_PATH _TWS_SETTINGS_PATH

RUN_LIVE=no
RUN_PAPER=no
DUAL_MODE=no
case "$TRADING_MODE" in
	live)
		RUN_LIVE=yes
		;;
	paper)
		RUN_PAPER=yes
		;;
	both)
		DUAL_MODE=yes
		export DUAL_MODE
		RUN_LIVE=yes
		RUN_PAPER=yes
		;;
	*)
		echo ".> Invalid TRADING_MODE: $TRADING_MODE" >&2
		exit 1
		;;
esac

if [[ "$RUN_LIVE" == "yes" ]] && ! validate_mode live; then
	RUN_LIVE=no
	echo ".> Live gateway will not start" >&2
fi
if [[ "$RUN_PAPER" == "yes" ]] && ! validate_mode paper; then
	RUN_PAPER=no
	echo ".> Paper gateway will not start" >&2
fi
if [[ "$TRADING_MODE" == "both" && ( "$RUN_LIVE" != "yes" || "$RUN_PAPER" != "yes" ) ]]; then
	echo ".> Dual mode requires valid live and paper profiles; exiting" >&2
	exit 1
fi
if [[ "$RUN_LIVE" != "yes" && "$RUN_PAPER" != "yes" ]]; then
	echo ".> No valid gateway mode remains; exiting" >&2
	exit 1
fi

# Run upstream pre-X hooks before starting the display server.
if [ -n "$START_SCRIPTS" ]; then
	run_scripts "$HOME/$START_SCRIPTS"
fi

# Start shared Xvfb, SSH, Java heap, and VNC services.
start_xvfb
setup_ssh
set_java_heap
start_vnc

# Preserve upstream hooks that require a working X environment.
if [ -n "$X_SCRIPTS" ]; then
	wait_x_socket
	run_scripts "$HOME/$X_SCRIPTS"
fi

if [[ "$RUN_LIVE" == "yes" ]]; then
	TRADING_MODE=live
	apply_mode_profile live
	select_mode_credentials live
	set_mode_paths live
	start_process
fi

if [[ "$RUN_PAPER" == "yes" ]]; then
	TRADING_MODE=paper
	apply_mode_profile paper
	select_mode_credentials paper
	# Disable duplicate SSH/VNC forwarding for the second mode.
	SSH_VNC_PORT=
	SSH_RDP_PORT=
	SSH_REMOTE_PORT=
	export SSH_VNC_PORT SSH_RDP_PORT SSH_REMOTE_PORT
	set_mode_paths paper
	if [[ "$RUN_LIVE" == "yes" ]]; then
		sleep 15
	fi
	start_process
fi

# Preserve upstream hooks that run after the selected Gateway sessions start.
if [ -n "$IBC_SCRIPTS" ]; then
	run_scripts "$HOME/$IBC_SCRIPTS"
fi

trap stop_ibc SIGINT SIGTERM
wait "${pid[@]}"
exit $?

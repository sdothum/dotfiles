#!/usr/bin/dash
# sdothum - 2016 (c) wtfpl

# X11 Initialization
# ══════════════════════════════════════════════════════════════════════════════

# Executed by startx (run your window manager from here):
#   startx -- -layout Multihead
# Note: .xinitrc takes precedence over .xsession, use either but ensure dbus is enabled

# ............................................................... Initialization

BOOTWM=$SESSION/boot:wm  # see console_login, user_login
WM=$HOME/.windowmanager
TIMEOUT=5                # sxhkd -t timeout

# rm -f $BOOTWM                                   # cancel autostart of wm if manually started
[ -e $WM ] || { pkill -KILL startx; exit; }
wm=$(cat $WM)
[ $wm = shell ] && { pkill -KILL startx; exit; }  # trap autostart wm set as shell

# ................................................................... User setup

# build installed terminal
cpu atom && TERM=xterm || TERM=alacritty

# kill any dangling shell sessions from prior xsessions
killall bash 2>/dev/null

# Where the default home folders have not already been created, generate them
[ -x /usr/bin/xdg-user-dirs-update ] && /usr/bin/xdg-user-dirs-update

# ...................................................................... Daemons

# # cut and paste (leaves small visible square icon on desktop if started here, see autostart)
autocutsel -selection CLIPBOARD -fork &
autocutsel -selection PRIMARY -fork &
# Enable automounting removable devices
exists udiskie && udiskie --automount --notify --no-tray &
alpine && /usr/libexec/pipewire-launcher
void 'runit' && pipewire >/dev/null 2>&1 &  # see windowschef autostart for mpd server
clipit -d &                                 # for webkit selections

# ........................................................................ D-Bus

# d-bus for file management, authentication, and other essential system processes
if exists dbus-launch && test -z "$DBUS_SESSION_BUS_ADDRESS"; then
    eval "$(dbus-launch --sh-syntax --exit-with-session)"
    echo "D-Bus per-session daemon address is: $DBUS_SESSION_BUS_ADDRESS"
fi
# export dbus for cron notifications, see notify
[ -e $HOME/.dbus ] || mkdir $HOME/.dbus
echo "export $(env | grep DBUS_SESSION_BUS_ADDRESS)" >$HOME/.dbus/Xdbus
chmod 600 $HOME/.dbus/Xdbus

# ................................................................ Gnome keyring

# eval $(/usr/bin/gnome-keyring-daemon --start --components=pkcs11,secrets,ssh)
# export SSH_AUTH_SOCK

# ........................................................................... UI

# ensure that gtk themes are applied uniformly in the desktop environment
export GTK2_RC_FILES="$HOME/.gtkrc-2.0"
export _JAVA_AWT_WM_NONREPARENTING=1

# # initialize keyboard
# [ $(hostname) = luna ] || setxkbmap us -variant colemak
# [ -e $HOME/.Xmodmap ] && xmodmap $HOME/.Xmodmap
# Ensure fonts are available to applications
xset +fp $HOME/.fonts
# xset fp rehash

# set arrowhead pointer instead of "X"
xsetroot -cursor_name left_ptr

# # autohide mouse pointer (conflicts with tabbed vimb, see autostart)
# exists unclutter && unclutter -idle 1 -jitter 2 -root &

# utf-8
xrdb -load $HOME/.Xresources

# login manager default
DEFAULTSESSION=windowchef
#echo $wm >$HOME/.xsession.trace

# ...................................................................... Display

set_display() { xrandr $OFF --output $1 --primary --mode $2 --rate 60 --dpi 96 --set TearFree on; }

interface=${interface:-$(interface dp || interface hdmi)}          # DEBUG: env interface=<interface> x
case $interface in
	# DP* ) OFF="--output $(interface hdmi) --off" || unset OFF; RGB='--set "Broadcast RGB" "Full"' ;;  # FOR: multiple interfaces to a single monitor
	DP*   ) OFF="--output $(interface hdmi) --off" || unset OFF ;;  # FOR: multiple interfaces to a single monitor
	HDMI* ) OFF="--output $(interface dp) --off"   || unset OFF ;;
	*     ) OFF="--output $(interface dp) --off"   || unset OFF ;;
esac
ditto interface "${OFF:-$interface}"

case $(hostname) in
	# luna ) xrandr --output DVI-D-1 --mode 1680x1050 --output HDMI-1 --primary --mode 1920x1080 --rate 60 --left-of DVI-D-1 --dpi 96 ;;
	luna ) xrandr --output HDMI-1 --mode 1920x1080  --rate 60 --dpi 96 ;;
	lumen) hdmi && set_display LVDS1 1920x1080 ;;
	motu ) set_display ${interface:-HDMI-0} 3440x1440 ;;
esac
# pulseeffects --gapplication-service &

# gpu nvidia && { nvidia_fan; nvidia-settings -a CurrentMetaMode='HDMI-0: 3440x1440 { HDMIArgbRange=Full }'; }

# ............................................................... Window manager

export XDG_CONFIG_HOME=$HOME/.config
export XDG_SESSION_TYPE=x11
export ROOT=${ROOT:-/tmp}
mv -f  $ROOT/$wm.log $ROOT/$wm.last.log 2>/dev/null
rm -f  $ROOT/$wm:*
rm -rf $ROOT/$wm/*         # windowchef tree
ditto -t $wm "starting.." >$ROOT/$wm.log

xexec() {
	pkill -f "$WM/draw --"  # kill any dangling panel processes
	pkill -f "fifo"
	pkill -f "firefox"
	pkill -f "pavucontrol"
	pkill -f "pulseaudio"
	# ROOT=$WME               # SEE: cirrus ENV NOTE: only /tmp logs are visible to menu log
	# enable debug trace by referencing log file
	export TRACE=$ROOT/$1.log

	# NOTE: these settings to prevent mouse lag (event queueing) appear to disable mounse completely!
	# nvidia-settings -a [gpu:0]/UnidirectionalSyncToDisplayDevice=0
	# nvidia-settings -a [gpu:0]/OglVideoSync=0
	# nvidia-settings -a [gpu:0]/ForceCompositionPipeline=0
	# nvidia-settings -a [gpu:0]/ForceFullCompositionPipeline=0
	nvidia-settings -a CurrentMetaMode="DP-0: 3440x1440" -a "SyncToVBlank=0" -a "AllowFlipping=0" -a "GLShowGraphicsVisualIndicator=0"

	# exec ck-launch-session dbus-launch --sh-syntax --exit-with-x11 $1 >$ROOT/$1.log 2>&1
	[ -e /tmp/ruler.log ] && ln -s /tmp/ruler.log $ROOT/$1.log

	while :; do
		$@ >>$ROOT/$1.log 2>&1
	   rc=$?
		ditto restart "$1 pid=$$ exited rc=$rc" >>"$ROOT/$1.log"

	   case $rc in
	      75) notify critical "$1" "restarted"; continue ;;
	      *)  break ;;  # terminate X session
	   esac
	done

	echo "$1 exited: $?" >>$ROOT/$1.log
}

setpath() {
	root=$1; shift
	path=$root
	for i in bin $@ ;do
		[ -d $root/$i ] && path=$path:$root/$i
	done
	export PATH=$(echo $path:$(echo $PATH | sed "s|$path:||g"))
}

xrdb -load $HOME/.Xresources
export SXHKD_SHELL=/usr/bin/dash

case $wm in
2b* )
	setpath $HOME/.config/2bwm cmd
	. $(which ENV)
	sxhkd -t $TIMEOUT -c $HOME/.config/2bwm/sxhkdrc &
	ruler -i -s /usr/bin/dash -c $HOME/.config/2bwm/rulerrc &
	$TERM &
	# autostart the panel in the terminal window (delay for celeron cpu)
	(sleep 0.15; autostart >/tmp/2bwm.log 2>&1) &
	xexec 2bwm ;;

au* )
	# . "$HOME/stow/caelwm/config/aureole-session.sh" ;;

	# export PATH="$HOME/.local/bin:$PATH"
	setpath "$HOME/.config/aureole"
	. "$HOME/.config/aureole/ENV"
	# Use the same persistent root as recipe/ENV, without assuming SESSION's value.
	touch "$WMSE/autostart:oneshot"

	aetherd >>"$WMLOG" 2>&1 &
	# Preserve the existing Cirrus branch's desktop setup and restart wrapper.
	sxhkd -t "$TIMEOUT" -c "$HOME/.config/aureole/sxhkdrc" >/tmp/sxhkd.log 2>&1 &
	xexec aureole -c "$HOME/.config/aureole/aureolerc" ;;

aw* ) xexec awesome ;;
be* )
	setpath $HOME/.config/berry
	xwallpaper --zoom $HOME/images/default
	sxhkd -t $TIMEOUT -c $HOME/.config/berry/sxhkdrc &
	conky clock auto
	$TERM &
	xexec berry ;;

bs* ) 
	setpath $HOME/.config/bspwm
	rm -f /tmp/bspwm-socket 2>/dev/null
	rm -f /tmp/bspwm.lock
	sxhkd -t $TIMEOUT -c $HOME/.config/bspwm/sxhkdrc &
	xexec bspwm ;;

bu* )
	$HOME/.screenlayout/budgie.sh
	autostart
	xexec budgie-session ;;

ci* )
	setpath $HOME/.config/cirrus
	. $(which ENV)
	touch $SESSION/cirrus/autostart:oneshot  # SEE: wm autostart

	# export CIRRUS_TRACE_RESTART=1
	pgrep -x zephyrd >/dev/null || {
		rm -f /run/user/1000/zephyr/zephyrd.sock
		# mkdir -p $WME/log
		# zephyrd >$WME/log/zephyrd.log &
		zephyrd >>/tmp/cirrus.log &
	}

	# tvover ${interface:-HDMI-0} 3440x1440
	sxhkd -t $TIMEOUT -c $HOME/.config/cirrus/sxhkdrc >/tmp/sxhkd.log &
	rm -f /tmp/ruler.log
	touch /tmp/ruler.log
	# ruler -i -s /usr/bin/dash -c $HOME/.config/cirrus/rulerrc 2>>/tmp/ruler.log &
	# $TERM &  # NOTE: cirrus cannot properly manage windows opened before it!
	# export CIRRUS_TRACE_STACK=1
	# export CIRRUS_TRACE_GEOMETRY_ENTER=1
	# export CIRRUS_TRACE_RESTART=1
	xexec cirrus -c $HOME/.config/cirrus/cirrusrc ;;

c*n ) xexec gnome-session-cinnamon ;;
dw* ) xexec dwm ;;

fa* )
	setpath $HOME/.config/faouzia
	. $(which ENV)
	touch $SESSION/faouzia/autostart:oneshot  # SEE: wm autostart

	# export FAOUZIA_TRACE_RESTART=1
	pgrep -x faouziad >/dev/null || {
		rm -f /run/user/1000/faouzia/faouziad.sock
		# mkdir -p $WME/log
		# faouziad >$WME/log/faouziad.log &
		faouziad >>/tmp/faouzia.log &
	}

	# tvover ${interface:-HDMI-0} 3440x14440
	sxhkd -t $TIMEOUT -c $HOME/.config/faouzia/sxhkdrc >/tmp/sxhkd.log &
	rm -f /tmp/ruler.log
	touch /tmp/ruler.log
	ruler -i -s /usr/bin/dash -c $HOME/.config/faouzia/rulerrc 2>>/tmp/ruler.log &
	# $TERM &  # NOTE: faouzia cannot properly manage windows opened before it!
	# export FAOUZIA_TRACE_STACK=1
	# export FAOUZIA_TRACE_GEOMETRY_ENTER=1
	xexec faouzia -c $HOME/.config/faouzia/faouziarc ;;

gn* ) xexec gnome-session ;;
go* ) xexec goomwwm ;;

he* )
	setpath $HOME/.config/herbstluftwm
	# export ROOT=$HOME/tmp
	export PANEL_BOTTOM=true
	. $(which ENV)
	which xdotool >/dev/null || $TERM &  # initial build install?
	$TERM &
	xexec herbstluftwm ;;

i3  ) xexec i3 ;;
kd* ) xexec startkde ;;
le* ) xexec leftwm ;;
lxd*) xexec lxsession ;;
lxq*) xexec startlxqt ;;
ma* ) xexec mate-session ;;
no* ) xexec notion ;;
op* ) xexec openbox-session ;;
rat*) xexec ratpoison ;;
raz*) xexec razor-session ;;
sp* ) xexec spectrwm ;;
st* ) xexec stumpwm ;;
su* ) xexec subtle ;;

wi* )
	setpath $HOME/.config/windowchef
	. $(which ENV)

	# tvover ${interface:-HDMI-0} 3440x14440
	sxhkd -t $TIMEOUT -c $HOME/.config/windowchef/sxhkdrc &
	ruler -i -s /usr/bin/dash -c $HOME/.config/windowchef/rulerrc &
	# $TERM &  # NOTE: windowchef cannot properly manage windows opened before it!
	xexec windowchef -c $HOME/.config/windowchef/windowchefrc ;;

wmi*) xexec wmii ;;
wm* )
	setpath $HOME/.config/wmutils
	xsetroot -solid grey20
	sxhkd -t $TIMEOUT -c $HOME/.config/wmutils/sxhkdrc &
	wew | yawee &
	$TERM &
	pwait wew ;;

wo* )
	setpath $HOME/.config/worm
	export BLACKBOARD=/tmp/worm:blackboard
	xwallpaper --zoom $HOME/images/default
	sxhkd -t $TIMEOUT -c $HOME/.config/worm/sxhkdrc &
	conky clock auto
	$TERM &
	xexec worm ;;

wt* )
	$TERM &
	xexec wtftw ;;

xf* ) xexec xfce4-session ;;
xm* ) xexec xmonad ;;
*   ) xexec $DEFAULTSESSION ;;
esac

# vim: set ft=sh: #

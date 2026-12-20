# Login scripts

The console_login and user_login scripts, once triggered by shell logins
e.g. config.fish
have now been deprecated in favour of the more elegant
turnstiled services boot-post and login-pre
which neatly isolate services and boot up housekeeping tasks from
the interactive shell login.

The old scripts are retained for historical purposes, in particular for
the hardware specific RAID configuration once used.

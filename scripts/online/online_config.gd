class_name OnlineConfig
extends RefCounted
## Where the shared world lives (the Supabase URL and the public anon key) and this game's build
## number. The admin (service role) key is never here: the server guards itself with RLS and RPC.

## Raise when the game changes in a way old builds must not write to a shared world
## (the server's worlds.min_build is compared with this).
const BUILD := 1

## The build sent to the server. Dev: --shared-build=<n> pretends to be another build (an old one).
static func build() -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shared-build="):
			return a.substr(15).to_int()
	return BUILD

## Read first wins: user://supabase.cfg (a friend's PC), then res://server/supabase/config.cfg
## (packed into the exe; ignored by git). Format: see config.example.cfg.
const PATHS := ["user://supabase.cfg", "res://server/supabase/config.cfg"]

## {url, anon_key}; empty strings when not set up.
static func load_cfg() -> Dictionary:
	for p in PATHS:
		var cf := ConfigFile.new()
		if cf.load(p) != OK:
			continue
		var url := str(cf.get_value("supabase", "url", "")).strip_edges().trim_suffix("/")
		var key := str(cf.get_value("supabase", "anon_key", "")).strip_edges()
		if url.begins_with("https://") and key != "":
			return {"url": url, "anon_key": key}
	return {"url": "", "anon_key": ""}

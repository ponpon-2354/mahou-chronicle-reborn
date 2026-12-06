extends Node
# Slice 4.04: the arrival movie that opens a new game. Web only: a <video> laid over the canvas (the mp4 sits next
# to index.html, outside the pck). The airship sound starts early, under the caption, from a second element; the
# picture itself always starts at 0 s. Whatever happens (no bridge, load error, no 'ended'), play_video() returns
# within FAILSAFE seconds, so the game can never stall here.
const SRC := "airship_arrival.mp4"
const FAILSAFE := 20.0
const START_TIMEOUT := 8.0

static func available() -> bool:
	return OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge")

func _js(code: String) -> String:
	if not available(): return "error"
	var r = JavaScriptBridge.eval("(function(){try{" + code + "}catch(e){return 'error';}})()", true)
	return str(r)

# Inside the tap that started the game: build both elements, unlock the picture element, start the sound.
func start_audio() -> void:
	_js("""
var w=window; if(w.__arr){try{w.__arr.v.remove();w.__arr.a.remove();}catch(e){}}
var src=new URL('%s',document.baseURI).href;
function mk(){var e=document.createElement('video');e.src=src;e.preload='auto';e.setAttribute('playsinline','');e.playsInline=true;return e;}
var a=mk(); a.style.display='none'; document.body.appendChild(a);
var v=mk(); v.muted=true; v.style.cssText='position:fixed;left:0;top:0;width:100vw;height:100vh;height:100dvh;object-fit:contain;background:#000;z-index:2147483000;pointer-events:none;visibility:hidden';
document.body.appendChild(v);
var s={a:a,v:v,state:'idle'}; w.__arr=s;
v.onplaying=function(){if(s.state==='starting'){s.state='playing';var t=setInterval(function(){a.volume=Math.max(0,a.volume-0.15);if(a.volume<=0.01){a.pause();clearInterval(t);}},60);}};
v.onended=function(){s.state='ended';}; v.onerror=function(){s.state='error';}; a.onerror=function(){};
var up=v.play(); if(up&&up.then){up.then(function(){v.pause();v.currentTime=0;}).catch(function(){});}
var ap=a.play(); if(ap&&ap.catch)ap.catch(function(){});
return 'ok';""" % SRC)

# Shows the picture from 0 s and waits until it ends (or fails / times out).
func play_video() -> void:
	if not available(): return
	var r := _js("""
var s=window.__arr; if(!s)return 'error'; s.state='starting';
var v=s.v; v.style.visibility='visible'; v.currentTime=0; v.muted=false;
var p=v.play();
if(p&&p.catch)p.catch(function(){v.muted=true;var q=v.play();if(q&&q.catch)q.catch(function(){s.state='error';});});
return 'ok';""")
	if r == "error": return
	var t0 := Time.get_ticks_msec()
	while true:
		await get_tree().create_timer(0.25).timeout
		var st := _js("return window.__arr?window.__arr.state:'error';")
		var secs := (Time.get_ticks_msec() - t0) / 1000.0
		if st == "ended" or st == "error": return
		if secs > FAILSAFE or (st == "starting" and secs > START_TIMEOUT): return

# Slice 4.05: play any sidecar mp4 fullscreen with its own sound (the Elena duel). Called right after the tap that
# advanced the last line, so the browser still counts it as part of that tap and allows sound. Returns true when the
# picture played to the end (or was cut by the failsafe after playing); false when it never started, so the caller
# can fall back to the in-battle effect.
func play_sidecar(src: String, failsafe: float) -> bool:
	if not available(): return false
	var r := _js("""
var w=window; if(w.__mv){try{w.__mv.v.remove();}catch(e){}}
var v=document.createElement('video'); v.src=new URL('%s',document.baseURI).href; v.preload='auto';
v.setAttribute('playsinline',''); v.playsInline=true;
v.style.cssText='position:fixed;left:0;top:0;width:100vw;height:100vh;height:100dvh;object-fit:contain;background:#000;z-index:2147483000;pointer-events:none;opacity:0;transition:opacity .3s';
document.body.appendChild(v);
var s={v:v,state:'starting'}; w.__mv=s;
v.onplaying=function(){if(s.state==='starting')s.state='playing';};
v.onended=function(){s.state='ended';}; v.onerror=function(){if(s.state!=='playing')s.state='error';};
requestAnimationFrame(function(){v.style.opacity='1';});
var p=v.play();
if(p&&p.catch)p.catch(function(){v.muted=true;var q=v.play();if(q&&q.catch)q.catch(function(){s.state='error';});});
return 'ok';""" % src)
	if r == "error": return false
	var t0 := Time.get_ticks_msec()
	var played := false
	while true:
		await get_tree().create_timer(0.25).timeout
		var st := _js("return window.__mv?window.__mv.state:'error';")
		var secs := (Time.get_ticks_msec() - t0) / 1000.0
		if st == "playing": played = true
		if st == "ended": break
		if st == "error": played = false; break
		if secs > failsafe: break
		if st == "starting" and secs > START_TIMEOUT: played = false; break
	_js("var s=window.__mv; if(s){try{s.v.pause();s.v.remove();}catch(e){} window.__mv=null;} return 'ok';")
	return played

func cleanup() -> void:
	_js("var s=window.__arr; if(s){try{s.a.pause();s.v.pause();s.v.remove();s.a.remove();}catch(e){} window.__arr=null;} return 'ok';")

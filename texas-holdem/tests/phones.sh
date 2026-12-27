#!/bin/bash
set -eu
url=$1
a="symbol-a-$$"
b="symbol-b-$$"
browser() { agent-browser --session "$1" --allowed-domains 127.0.0.1 "${@:2}"; }
trap 'browser "$a" close >/dev/null; browser "$b" close >/dev/null' EXIT
check() { test "$(browser "$1" eval "$2")" = true; }
for session in "$a" "$b"; do
    browser "$session" open "$url" >/dev/null
    browser "$session" wait --fn '!document.querySelector("button").disabled' >/dev/null
    check "$session" 'document.cookie === "" && document.querySelector("output").textContent === ""'
    browser "$session" hover 'button:first-of-type' >/dev/null
    browser "$session" mouse down >/dev/null
    browser "$session" wait --fn 'document.querySelector("output").textContent.length === 1' >/dev/null
done
first=$(browser "$a" eval 'document.querySelector("output").textContent')
second=$(browser "$b" eval 'document.querySelector("output").textContent')
test "$first" != "$second"
check "$a" 'document.querySelector("h1").textContent === "Seat 1"'
check "$b" 'document.querySelector("h1").textContent === "Seat 2"'
browser "$a" mouse up >/dev/null
check "$a" 'document.querySelector("output").textContent === ""'
check "$b" 'window.dispatchEvent(new Event("blur")); document.querySelector("output").textContent === ""'
browser "$b" mouse up >/dev/null
browser "$b" open "$url" >/dev/null
browser "$b" wait --fn 'document.querySelector("h1").textContent === "Seat 2"' >/dev/null
check "$b" 'document.querySelector("output").textContent === ""'
browser "$a" tab new "$url" >/dev/null
browser "$a" wait --fn 'document.querySelector("h1").textContent === "Seat 1"' >/dev/null
browser "$a" hover 'button:first-of-type' >/dev/null
browser "$a" mouse down >/dev/null
browser "$a" wait --fn 'document.querySelector("output").textContent.length === 1' >/dev/null
test "$(browser "$a" eval 'document.querySelector("output").textContent')" = "$first"
check "$a" 'window.dispatchEvent(new Event("pointercancel")); document.querySelector("output").textContent === ""'
browser "$a" mouse up >/dev/null
browser "$a" reload >/dev/null
browser "$a" wait --fn 'document.querySelector("h1").textContent === "Seat 1"' >/dev/null
browser "$a" click '#leave' >/dev/null
browser "$a" wait --fn 'document.querySelector("h1").textContent === "You left"' >/dev/null
browser "$a" open "$url" >/dev/null
browser "$a" wait --fn 'document.querySelector("h1").textContent === "Seat 1"' >/dev/null
check "$a" 'document.querySelector("output").textContent === ""'

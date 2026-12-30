#!/bin/sh
cd "$(dirname "$(readlink -f "$0")")" && exec ./godot --main-pack lancador.pck

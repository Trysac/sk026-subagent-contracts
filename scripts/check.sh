#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
'mix' 'deps.get' '--check-locked'
'elixir' 'scripts/check.exs'

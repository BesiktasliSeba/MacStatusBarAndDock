#!/bin/bash
# FEATURE: webapps
# Part 1 of 8 of the made-to-fail copies of msbdwebapp (webapps/helper/main.m): see test-webapptool.sh, whose flows must catch each of them.
exec bash "$(dirname "$0")/test-webapptool.sh" --part 1/8

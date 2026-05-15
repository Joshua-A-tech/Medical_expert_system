#!/bin/bash
echo "🚀 Starting Clinical Expert System Web Server..."
echo ""
swipl -f web_api.pl -g start_server -t halt

#!/usr/bin/env python3
"""Usage : python tools/voices/generate_week.py <semaine.json> [--dry-run]"""
import sys

from voice_cache import main

sys.exit(main())

import json
import re

# Check JSON-LD in index.html
with open('index.html', 'r', encoding='utf-8') as f:
    content = f.read()

# Find all script type=application/ld+json blocks
pattern = r'<script type="application/ld\+json">\s*(\{.*?\})\s*</script>'
scripts = re.findall(pattern, content, re.DOTALL)
for i, script in enumerate(scripts):
    try:
        json.loads(script)
        print(f'index.html JSON-LD #{i+1}: VALID')
    except json.JSONDecodeError as e:
        print(f'index.html JSON-LD #{i+1}: INVALID - {e}')

# Check download.html
with open('download.html', 'r', encoding='utf-8') as f:
    content = f.read()

scripts = re.findall(pattern, content, re.DOTALL)
for i, script in enumerate(scripts):
    try:
        json.loads(script)
        print(f'download.html JSON-LD #{i+1}: VALID')
    except json.JSONDecodeError as e:
        print(f'download.html JSON-LD #{i+1}: INVALID - {e}')
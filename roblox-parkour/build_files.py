"""Genera ParkourCielo.rbxmx (modelo) y ParkourCielo.rbxlx (lugar) a partir del script."""
from pathlib import Path

here = Path(__file__).parent
src = (here / "ParkourCielo.server.lua").read_text(encoding="utf-8")
assert "]]>" not in src

script_xml = f'''<Item class="Script" referent="RBX1">
		<Properties>
			<string name="Name">ParkourCielo</string>
			<ProtectedString name="Source"><![CDATA[{src}]]></ProtectedString>
		</Properties>
	</Item>'''

header = '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'

(here / "ParkourCielo.rbxmx").write_text(f"{header}\n\t{script_xml}\n</roblox>\n", encoding="utf-8")
(here / "ParkourCielo.rbxlx").write_text(
    f'''{header}
	<Item class="ServerScriptService" referent="RBX0">
		<Properties>
			<string name="Name">ServerScriptService</string>
		</Properties>
		{script_xml}
	</Item>
</roblox>
''', encoding="utf-8")
print("ok")

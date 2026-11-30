import html, sys
import xml.sax.saxutils as sx
import xml.dom.minidom as md

cells = []


def val(lines):
    return sx.quoteattr("<br>".join(
        (f"<b>{html.escape(l)}</b>" if i == 0 else html.escape(l)) for i, l in enumerate(lines)))


def box(key, lines, x, y, w, h, fill, stroke, font):
    st = (f"rounded=1;whiteSpace=wrap;html=1;arcSize=12;fillColor={fill};strokeColor={stroke};"
          f"fontColor={font};fontSize=12;strokeWidth=1.2;")
    cells.append(f'<mxCell id="{key}" value={val(lines)} style="{st}" vertex="1" parent="1">'
                 f'<mxGeometry x="{x}" y="{y}" width="{w}" height="{h}" as="geometry"/></mxCell>')


n = [0]


def edge(a, b, dashed=False):
    n[0] += 1
    if dashed:
        st = ("edgeStyle=none;html=1;strokeColor=#888780;strokeWidth=1.2;dashed=1;endArrow=none;"
              "exitX=1;exitY=0.5;entryX=0;entryY=0.5;")
    else:
        st = ("edgeStyle=orthogonalEdgeStyle;html=1;strokeColor=#5F5E5A;strokeWidth=1.6;endArrow=block;endFill=1;"
              "exitX=0.5;exitY=1;entryX=0.5;entryY=0;")
    cells.append(f'<mxCell id="ed{n[0]}" value="" style="{st}" edge="1" parent="1" source="{a}" target="{b}">'
                 f'<mxGeometry relative="1" as="geometry"/></mxCell>')


GREEN = ("#E1F5EE", "#0F6E56", "#04342C")
GRAY = ("#F1EFE8", "#5F5E5A", "#2C2C2A")
ORNG = ("#FAEEDA", "#854F0B", "#633806")

steps = [
    ("s0", ["ITSM and DSI automation", "Dispatch a plan-only request"], GRAY, 46),
    ("s1", ["Pull request on GitHub", "IaC repo, configs/ YAML"], GREEN, 46),
    ("s2", ["Review and merge to main", "Mandatory code owner review"], GREEN, 46),
    ("s3", ["env0 plan", "One state per project and env"], GREEN, 46),
    ("s4", ["env0 approval", "Required before any apply"], GREEN, 46),
    ("s5", ["env0 apply", "Fabric items and AZDO artifacts"], GREEN, 46),
    ("s6", ["Scaffold and pipelines in AZDO", "Files on feature/fet-1, paused"], GREEN, 46),
    ("s7", ["Pull request in Azure DevOps", "feature/fet-1 to develop to main"], GREEN, 46),
    ("s8", ["Release pipeline", "Approval, then Fabric deployment"], GREEN, 46),
]
gates = {
    "s1": ("g1", ["Automatic checks", "Schema, validate, terraform test", "GitHub CI wiring [TO CONFIRM]"], 56),
    "s2": ("g2", ["Branch protection", "CODEOWNERS: infra-automation"], 46),
    "s3": ("g3", ["Contract and safety checks", "Preconditions, prevent_destroy"], 46),
    "s4": ("g4", ["Approval gate in env0", "Controlled by DSI, plan reviewed"], 46),
    "s7": ("g5", ["Branch policies and build", "Reviewers, Sonar, IT/DSI approval",
                  "Develop policies pending (G04)"], 64),
    "s8": ("g6", ["Environment approval", "Shared fabric-approval group"], 46),
}
Y0, STEP = 20, 70
for i, (k, l, c, h) in enumerate(steps):
    y = Y0 + i * STEP
    box(k, l, 60, y, 300, h, *c)
    if k in gates:
        gk, gl, gh = gates[k]
        box(gk, gl, 440, y + h / 2 - gh / 2, 280, gh, *ORNG)
        edge(k, gk, True)
for a, b in zip(steps, steps[1:]):
    edge(a[0], b[0])
box("lg1", ["Automated step"], 60, 670, 130, 26, *GREEN)
box("lg2", ["Validation gate"], 220, 670, 130, 26, *ORNG)

xml = ('<mxfile host="app.diagrams.net"><diagram name="End-to-end flow" id="f1">'
       '<mxGraphModel dx="1000" dy="800" grid="1" gridSize="10" guides="1" tooltips="1" connect="1" arrows="1" '
       'fold="1" page="1" pageScale="1" pageWidth="800" pageHeight="740" math="0" shadow="0">'
       '<root><mxCell id="0"/><mxCell id="1" parent="0"/>' + "".join(cells) + '</root></mxGraphModel></diagram></mxfile>')
md.parseString(xml)
open(sys.argv[1], "w", encoding="utf-8").write(xml)
print("ok", len(cells))

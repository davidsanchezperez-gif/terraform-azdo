import html, sys
import xml.sax.saxutils as sx
import xml.dom.minidom as md

cells = []
counter = [1]


def nid():
    counter[0] += 1
    return f"e{counter[0]}"


def val(lines):
    if isinstance(lines, str):
        lines = [lines]
    return sx.quoteattr("<br>".join(html.escape(l) for l in lines))


C = {
    "cfg": ("#F1EFE8", "#5F5E5A", "#2C2C2A"),
    "val": ("#FAEEDA", "#854F0B", "#412402"),
    "fab": ("#E6F1FB", "#185FA5", "#042C53"),
    "az": ("#E1F5EE", "#0F6E56", "#04342C"),
    "off": ("#FFFFFF", "#888780", "#5F5E5A"),
    "ext": ("#FFFFFF", "#185FA5", "#185FA5"),
    "extaz": ("#FFFFFF", "#0F6E56", "#0F6E56"),
}


def box(key, lines, x, y, w, h, kind, dashed=False, size=12):
    f, s, t = C[kind]
    st = (f"rounded=1;whiteSpace=wrap;html=1;arcSize=10;fillColor={f};strokeColor={s};"
          f"fontColor={t};fontSize={size};strokeWidth=1.2;")
    if dashed:
        st += "dashed=1;dashPattern=6 4;"
    cells.append(f'<mxCell id="{key}" value={val(lines)} style="{st}" vertex="1" parent="1">'
                 f'<mxGeometry x="{x}" y="{y}" width="{w}" height="{h}" as="geometry"/></mxCell>')


def lane(key, title, x, y, w, h, kind):
    f, s, t = C[kind]
    st = (f"rounded=1;whiteSpace=wrap;html=1;arcSize=2;fillColor=none;strokeColor={s};fontColor={t};"
          "fontSize=14;fontStyle=1;verticalAlign=top;align=left;spacingLeft=12;spacingTop=8;"
          "dashed=1;strokeWidth=1.5;")
    cells.append(f'<mxCell id="{key}" value={val(title)} style="{st}" vertex="1" parent="1">'
                 f'<mxGeometry x="{x}" y="{y}" width="{w}" height="{h}" as="geometry"/></mxCell>')


def edge(a, b, label="", color="#5F5E5A", dashed=False):
    st = (f"edgeStyle=orthogonalEdgeStyle;rounded=1;html=1;strokeColor={color};strokeWidth=1.6;"
          f"endArrow=block;endFill=1;fontSize=11;fontColor={color};labelBackgroundColor=#FFFFFF;")
    if dashed:
        st += "dashed=1;"
    v = val(label) if label else '""'
    cells.append(f'<mxCell id="{nid()}" value={v} style="{st}" edge="1" parent="1" '
                 f'source="{a}" target="{b}"><mxGeometry relative="1" as="geometry"/></mxCell>')


def text(lines, x, y, w, h, size=20, bold=True):
    st = (f"text;html=1;align=left;verticalAlign=middle;fontSize={size};"
          f"fontStyle={1 if bold else 0};fontColor=#2C2C2A;")
    cells.append(f'<mxCell id="{nid()}" value={val(lines)} style="{st}" vertex="1" parent="1">'
                 f'<mxGeometry x="{x}" y="{y}" width="{w}" height="{h}" as="geometry"/></mxCell>')


text("What the solution creates, and how it is controlled", 20, 10, 900, 32, 20)
text("Everything is declared in one YAML per project and environment; nothing is applied without review.",
     20, 44, 1000, 22, 12, False)

# Column 1: config
lane("l_cfg", "1. Declare", 20, 90, 270, 400, "cfg")
box("cfg", ["configs/<project>/<env>.yaml", "Single source of truth:", "workspaces, artifacts, pipelines,",
            "repo, variables"], 40, 140, 230, 100, "cfg")
box("tpl", ["Templates", "implementation_repositories/", "notebooks/"], 40, 280, 230, 80, "cfg")

# Column 2: controls
lane("l_val", "2. Validate and approve", 340, 90, 270, 400, "val")
box("v1", ["Automatic checks", "JSON schema, contract rules,", "terraform test"], 360, 140, 230, 72, "val")
box("v2", ["Pull request", "Code owner review", "(CODEOWNERS)"], 360, 250, 230, 72, "val")
box("v3", ["env0 plan and approval", "DSI governs apply", "one state per project/env"], 360, 360, 230, 72, "val")

# Column 3: Fabric
lane("l_fab", "3a. Microsoft Fabric", 660, 90, 300, 400, "fab")
box("f1", ["Workspaces + role assignments", "workspaces created by DSI,", "only looked up here"], 680, 140, 260, 66, "ext", True)
box("f2", ["Lakehouse and Warehouse", "data stores (prevent_destroy)"], 680, 235, 260, 56, "fab")
box("f3", ["Environment + Notebook", "Spark settings and code"], 680, 320, 260, 56, "fab")
box("f4", ["Deployment pipeline", "test only for now"], 680, 405, 260, 56, "off", True)

# Column 4: Azure DevOps
lane("l_az", "3b. Azure DevOps", 1010, 90, 310, 400, "az")
box("a1", ["Repo scaffold", "repo created by DSI;", "branch and base files added"], 1030, 140, 270, 66, "az")
box("a2", ["3 pipelines", "build, PR review, release", "created paused"], 1030, 235, 270, 66, "az")
box("a3", ["Variable group", "Fabric and DevOps ids"], 1030, 330, 270, 56, "az")
box("a4", ["Branch policies", "pending DSI decision"], 1030, 415, 270, 56, "off", True)

# Legend
box("lg1", ["Created by Terraform"], 20, 520, 170, 28, "az", False, 11)
box("lg2", ["Looked up, not created"], 210, 520, 170, 28, "ext", True, 11)
box("lg3", ["Disabled or pending"], 400, 520, 170, 28, "off", True, 11)
box("lg4", ["Control"], 590, 520, 170, 28, "val", False, 11)
box("lg5", ["Config"], 780, 520, 170, 28, "cfg", False, 11)

AM, GR, BL = "#854F0B", "#5F5E5A", "#185FA5"
edge("cfg", "v1", "checked", AM)
edge("v1", "v2", "", AM)
edge("v2", "v3", "merged", AM)
edge("tpl", "a1", "files", GR, True)
edge("v3", "f1", "apply", BL)
edge("v3", "a1", "apply", "#0F6E56")
edge("f1", "f2")
edge("f2", "f3")
edge("f3", "f4", "", GR, True)
edge("a1", "a2")
edge("a2", "a3")
edge("a2", "a4", "", GR, True)
edge("f3", "a3", "ids", GR, True)

xml = ('<mxfile host="app.diagrams.net"><diagram name="Executive overview" id="x1">'
       '<mxGraphModel dx="1400" dy="800" grid="1" gridSize="10" guides="1" tooltips="1" connect="1" '
       'arrows="1" fold="1" page="1" pageScale="1" pageWidth="1400" pageHeight="620" math="0" shadow="0">'
       '<root><mxCell id="0"/><mxCell id="1" parent="0"/>' + "".join(cells) +
       '</root></mxGraphModel></diagram></mxfile>')
md.parseString(xml)
open(sys.argv[1], "w", encoding="utf-8").write(xml)
print("ok", len(cells))

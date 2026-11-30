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
    "fab": ("#E6F1FB", "#185FA5", "#042C53"),
    "az": ("#E1F5EE", "#0F6E56", "#04342C"),
    "off": ("#FFFFFF", "#888780", "#5F5E5A"),
    "ext": ("#FFFFFF", "#185FA5", "#185FA5"),
    "extaz": ("#FFFFFF", "#0F6E56", "#0F6E56"),
}


def box(key, lines, x, y, w, h, kind, dashed=False, size=12):
    f, s, t = C[kind]
    st = (f"rounded=1;whiteSpace=wrap;html=1;arcSize=8;fillColor={f};strokeColor={s};"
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


SIDES = {"r": (1, 0.5), "l": (0, 0.5), "t": (0.5, 0), "b": (0.5, 1)}


def edge(a, sa, b, sb, label="", color="#5F5E5A", dashed=False):
    ex, ey = SIDES[sa]
    nx, ny = SIDES[sb]
    st = (f"edgeStyle=orthogonalEdgeStyle;rounded=0;html=1;strokeColor={color};strokeWidth=1.6;"
          f"endArrow=block;endFill=1;fontSize=11;fontColor={color};labelBackgroundColor=#FFFFFF;"
          f"exitX={ex};exitY={ey};entryX={nx};entryY={ny};")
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


text("platform-automation-processing: resources created per environment", 20, 10, 1200, 32, 20)
text("One YAML and one env0 state per environment. Each row reads left to right: config file, then the resources it creates. "
     "Only DEV manages Azure DevOps and the test deployment pipeline.", 20, 44, 1500, 22, 12, False)

XS = [330, 600, 870, 1140, 1410]
W = 230
H = 90
CW = 230

lane("l_cfg", "configs/platform-automation-processing/", 20, 90, 270, 1180, "cfg")

# ---- Lane 1: Fabric DEV
lane("l_fd", "Microsoft Fabric - DEV", 310, 90, 1360, 250, "fab")
box("dev", ["dev.yaml", "artifacts"], 40, 130, CW, H, "cfg")
box("dw", ["Workspace lookups", "GLB DEV PLATFORM AUTOMATION,", "GLB DEV PLATFORM AUTOMATION PROCESSING",
           "+ 8 FET/INT/QUA/PRD read-only"], XS[0], 130, W, H, "ext", True, 10)
box("dlh", ["Lakehouse", "lh_platform_processing", "in ... PLATFORM AUTOMATION"], XS[1], 130, W, H, "fab", False, 11)
box("den", ["Fabric Environment", "envrt_platform_processing_spark", "+ Spark settings"], XS[2], 130, W, H, "fab", False, 11)
box("dnb", ["Notebook", "nb_platform_processing_ingest", "depends_on lakehouse + environment"], XS[3], 130, W, H, "fab", False, 11)
box("dtc", ["dev.yaml", "deployment_pipeline_creation_test"], 40, 245, CW, 70, "cfg")
box("dpt", ["Deployment pipeline (test)", "pl_platform_processing_empty_test", "2 empty stages: DEV, QUA"], XS[0], 235, W, 90, "fab", False, 11)
box("dpa", ["Role assignments", "Admin x2 (users)"], XS[1], 235, W, 90, "fab", False, 11)

# ---- Lane 2: Azure DevOps
lane("l_az", "Azure DevOps (DEV state only, project Fabric Workspaces)", 310, 360, 1360, 400, "az")
box("azc", ["dev.yaml", "azure_devops", "repository, pipelines,", "scaffold_parameters"], 40, 520, CW, 90, "cfg")
box("vgc", ["Shared variable groups", "fabric-common-deployment", "read-only, owned by DSI"], XS[2], 410, W, H, "extaz", True, 11)
box("vg", ["Variable group (generated)", "fabric-glb-platform-automation-", "processing-deployment"], XS[3], 410, W, H, "az", False, 11)
box("vga", ["Authorization of the", "variable group for", "the 3 pipelines"], XS[4], 410, W, H, "az", False, 11)
box("repo", ["Git repository", "fabric-glb-platform-automation-", "processing (created by DSI)"], XS[0], 520, W, H, "extaz", True, 11)
box("br", ["Branch", "feature/fet-1", "(develop already exists)"], XS[1], 520, W, H, "az", False, 11)
box("sc", ["Scaffold files", "3 pipeline YAMLs, worker config,", "CODEOWNERS (one commit each)"], XS[2], 520, W, H, "az", False, 11)
box("pl", ["3 build definitions (paused)", "main-build, pr-code-review,", "main-release"], XS[3], 520, W, H, "az", False, 11)
box("tpl", ["implementation_repositories/", "templates rendered with", "scaffold_parameters"], XS[2], 640, W, H, "cfg", False, 11)
box("pol", ["Branch policies on develop", "skipped: branch already exists", "pending DSI decision (G04)"], XS[3], 640, W, H, "off", True, 11)

# ---- Lane 3: other environments
lane("l_fo", "Microsoft Fabric - FET, INT, QUA, PRD (same 3 artifacts, no Azure DevOps, no test pipeline)", 310, 780, 1360, 490, "fab")
envs = [
    ("fet", "FET", "feature/fet-1"),
    ("int", "INT", "develop"),
    ("qua", "QUA", "no Git branch set"),
    ("prd", "PRD", "no Git branch set"),
]
for i, (k, E, br) in enumerate(envs):
    y = 830 + i * 110
    box(k, [k + ".yaml", "artifacts"], 40, y, CW, H, "cfg")
    box(k + "w", ["Workspace lookups x2", f"GLB {E} PLATFORM AUTOMATION,", f"GLB {E} PLATFORM AUTOMATION PROCESSING",
                  f"Git: {br}"], XS[0], y, W, H, "ext", True, 10)
    box(k + "lh", ["Lakehouse", "lh_platform_processing", f"in GLB {E} PLATFORM AUTOMATION"], XS[1], y, W, H, "fab", False, 10)
    box(k + "en", ["Fabric Environment", "envrt_platform_processing_spark", "+ Spark settings"], XS[2], y, W, H, "fab", False, 11)
    box(k + "nb", ["Notebook", "nb_platform_processing_ingest", "depends_on lakehouse + environment"], XS[3], y, W, H, "fab", False, 11)

# Legend
box("lg1", ["Created by Terraform"], 20, 1290, 170, 28, "az", False, 11)
box("lg2", ["Looked up, not created"], 210, 1290, 170, 28, "ext", True, 11)
box("lg3", ["Skipped by current config"], 400, 1290, 190, 28, "off", True, 11)
box("lg4", ["Config or template file"], 610, 1290, 170, 28, "cfg", False, 11)

BL, GN, GR = "#185FA5", "#0F6E56", "#5F5E5A"
edge("dev", "r", "dw", "l", "", BL, True)
edge("dw", "r", "dlh", "l")
edge("dlh", "r", "den", "l", "depends_on")
edge("den", "r", "dnb", "l")
edge("dtc", "r", "dpt", "l", "", BL, True)
edge("dpt", "r", "dpa", "l")
edge("dnb", "b", "vg", "t", "workspace, lakehouse, environment ids", GR)
edge("vgc", "r", "vg", "l", "listed in", GR, True)
edge("vg", "r", "vga", "l")
edge("azc", "r", "repo", "l", "", GN, True)
edge("repo", "r", "br", "l")
edge("br", "r", "sc", "l")
edge("sc", "r", "pl", "l")
edge("pl", "r", "vga", "b", "pipeline ids")
edge("tpl", "t", "sc", "b", "files", GR, True)
edge("pl", "b", "pol", "t", "build validation", GR, True)
for k, E, br in envs:
    edge(k, "r", k + "w", "l", "", BL, True)
    edge(k + "w", "r", k + "lh", "l")
    edge(k + "lh", "r", k + "en", "l", "depends_on")
    edge(k + "en", "r", k + "nb", "l")

xml = ('<mxfile host="app.diagrams.net"><diagram name="platform-automation-processing" id="p1">'
       '<mxGraphModel dx="1400" dy="900" grid="1" gridSize="10" guides="1" tooltips="1" connect="1" '
       'arrows="1" fold="1" page="1" pageScale="1" pageWidth="1750" pageHeight="1350" math="0" shadow="0">'
       '<root><mxCell id="0"/><mxCell id="1" parent="0"/>' + "".join(cells) +
       '</root></mxGraphModel></diagram></mxfile>')
md.parseString(xml)
open(sys.argv[1], "w", encoding="utf-8").write(xml)
print("ok", len(cells))

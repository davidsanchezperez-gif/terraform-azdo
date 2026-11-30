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


def box(key, lines, x, y, w, h, kind, dashed=False):
    f, s, t = C[kind]
    st = (f"rounded=1;whiteSpace=wrap;html=1;arcSize=8;fillColor={f};strokeColor={s};"
          f"fontColor={t};fontSize=11;strokeWidth=1;")
    if dashed:
        st += "dashed=1;dashPattern=6 4;"
    cells.append(f'<mxCell id="{key}" value={val(lines)} style="{st}" vertex="1" parent="1">'
                 f'<mxGeometry x="{x}" y="{y}" width="{w}" height="{h}" as="geometry"/></mxCell>')


def lane(key, title, x, y, w, h, kind):
    f, s, t = C[kind]
    st = (f"rounded=1;whiteSpace=wrap;html=1;arcSize=2;fillColor=none;strokeColor={s};fontColor={t};"
          "fontSize=13;fontStyle=1;verticalAlign=top;align=left;spacingLeft=10;spacingTop=6;"
          "dashed=1;strokeWidth=1.5;")
    cells.append(f'<mxCell id="{key}" value={val(title)} style="{st}" vertex="1" parent="1">'
                 f'<mxGeometry x="{x}" y="{y}" width="{w}" height="{h}" as="geometry"/></mxCell>')


def edge(a, b, label="", color="#5F5E5A", dashed=False, w=1.4):
    st = (f"edgeStyle=orthogonalEdgeStyle;rounded=1;html=1;strokeColor={color};strokeWidth={w};"
          f"endArrow=block;endFill=1;fontSize=10;fontColor={color};labelBackgroundColor=#FFFFFF;")
    if dashed:
        st += "dashed=1;"
    v = val(label) if label else '""'
    cells.append(f'<mxCell id="{nid()}" value={v} style="{st}" edge="1" parent="1" '
                 f'source="{a}" target="{b}"><mxGeometry relative="1" as="geometry"/></mxCell>')


def text(lines, x, y, w, h, size=18, bold=True):
    st = (f"text;html=1;align=left;verticalAlign=middle;fontSize={size};"
          f"fontStyle={1 if bold else 0};fontColor=#2C2C2A;")
    cells.append(f'<mxCell id="{nid()}" value={val(lines)} style="{st}" vertex="1" parent="1">'
                 f'<mxGeometry x="{x}" y="{y}" width="{w}" height="{h}" as="geometry"/></mxCell>')


text("Resources created and their dependencies on the config files", 20, 8, 900, 30, 18)
text("Solid arrow: resource dependency. Blue dashed: driven by a YAML key. Dashed box: lookup of a "
     "DSI-owned resource, or disabled / skipped by the current config.", 20, 38, 1200, 20, 11, False)

box("schema", ["config.schema.json", "validates every configs/*/*.yaml (check-jsonschema)"], 20, 70, 270, 46, "val")
box("env0v", ["env0 variables", "config_path + environment (one state each)"], 330, 70, 270, 46, "val")
box("contract", ["validation.tf: terraform_data.contract",
                 "preconditions: deps, workspaces, names, AZDO bindings"], 640, 70, 370, 46, "val")
box("tests", ["tests/*.tftest.hcl", "terraform test, mocked providers"], 1050, 70, 230, 46, "val")

lane("cfgl", "configs/<project>/<env>.yaml", 20, 140, 290, 800, "cfg")
ck = [
    ("c_proj", ["project, layer, owners", "environments, schema_version"]),
    ("c_ws", ["artifacts[type=workspace]", "name, role_assignments, git_integration"]),
    ("c_items", ["artifacts[lakehouse | warehouse |", "environment | data_pipeline]"]),
    ("c_nb", ["artifacts[type=notebook]", "environment, source, depends_on"]),
    ("c_dpe", ["deployment_pipelines_enabled", "artifacts[deployment_pipeline] (+admins)"]),
    ("c_dpt", ["deployment_pipeline_creation_test", "name, stages, admins"]),
    ("c_mgmt", ["azure_devops.management.*", "on/off flag per AZDO resource group"]),
    ("c_repo", ["azure_devops.repository", "name, default/existing branches, scaffold"]),
    ("c_par", ["azure_devops.scaffold_parameters", "agent pool, groups, environment, Sonar, KV"]),
    ("c_pipes", ["azure_devops.pipelines", "yaml_path, queue_status, authorize_approval"]),
    ("c_pol", ["azure_devops.branch_policy", "branch, reviewers, build validation"]),
    ("c_vg", ["fabric_variable_group, fabric_bindings,", "variable_groups, additional_authorizations"]),
]
for i, (k, l) in enumerate(ck):
    box(k, l, 35, 190 + i * 62, 260, 46, "cfg")
box("x_impl", ["implementation_repositories/**", "*.tftpl rendered, .whl rejected"], 20, 960, 290, 46, "cfg")
box("x_nb", ["notebooks/notebook-content.py", "source of the Fabric notebook"], 20, 1020, 290, 46, "cfg")

lane("fabl", "Microsoft Fabric", 430, 140, 300, 800, "fab")
box("f_ws", ["data fabric_workspace x N", "lookup only, DSI creates them"], 450, 190, 260, 50, "ext", True)
box("f_ra", ["fabric_workspace_role_assignment", "optional, per role_assignments"], 450, 260, 260, 50, "fab")
box("f_lh", ["fabric_lakehouse / fabric_warehouse", "in the referenced workspace"], 450, 340, 260, 50, "fab")
box("f_env", ["fabric_environment", "+ fabric_spark_environment_settings"], 450, 420, 260, 50, "fab")
box("f_nb", ["fabric_notebook", "uses workspace + environment ids"], 450, 500, 260, 50, "fab")
box("f_dp", ["fabric_data_pipeline", "none declared for Platform"], 450, 580, 260, 50, "off", True)
box("f_mdp", ["fabric_deployment_pipeline (managed)",
              "disabled; old ones forgotten, not destroyed"], 450, 650, 260, 56, "off", True)
box("f_ct", ["fabric_deployment_pipeline.creation_test", "+ role_assignment Admin per user",
             "prevent_destroy"], 450, 730, 260, 64, "fab")

lane("azl", "Azure DevOps", 790, 140, 330, 1000, "az")
box("a_repo", ["data azuredevops_git_repository", "lookup, DSI creates the repo"], 810, 190, 290, 50, "extaz", True)
box("a_br", ["azuredevops_git_repository_branch", "feature/fet-1 ; develop is imported"], 810, 265, 290, 50, "az")
box("a_sc", ["azuredevops_git_repository_file x N",
             "one commit per scaffold file + CODEOWNERS"], 810, 340, 290, 50, "az")
box("a_bd", ["azuredevops_build_definition x 3", "main-build, pr-code-review, main-release",
             "queue_status paused"], 810, 415, 290, 64, "az")
box("a_pol", ["branch policies on develop", "min reviewers, comments, squash, build validation",
              "skipped: develop already exists (G04)"], 810, 505, 290, 64, "off", True)
box("a_aut", ["pipeline_authorization: template repo,", "approval Environment, additional",
              "all off in current config"], 810, 595, 290, 64, "off", True)
box("a_vg", ["azuredevops_variable_group (generated)",
             "fabric_variable_group: Fabric + AZDO ids"], 810, 685, 290, 50, "az")
box("a_vgd", ["data azuredevops_variable_group", "shared groups referenced, read-only"],
    810, 760, 290, 50, "extaz", True)
box("a_vga", ["pipeline_authorization for variable groups", "only owned groups"], 810, 835, 290, 50, "az")
box("a_nbf", ["azuredevops_git_repository_file (notebooks)",
              "notebook_files: false for Platform"], 810, 910, 290, 50, "off", True)

box("lg1", ["Created resource"], 1160, 140, 130, 28, "az")
box("lg2", ["Lookup / read-only"], 1160, 176, 130, 28, "extaz", True)
box("lg3", ["Disabled or skipped"], 1160, 212, 130, 28, "off", True)
box("lg4", ["Validation"], 1160, 248, 130, 28, "val")
box("lg5", ["Config file"], 1160, 284, 130, 28, "cfg")

BL = "#185FA5"
GR = "#5F5E5A"
AM = "#854F0B"
edge("schema", "cfgl", "validates", AM, True)
edge("env0v", "cfgl", "selects 1 file", AM, True)
edge("contract", "c_items", "", AM, True)
edge("c_ws", "f_ws", "", BL, True)
edge("c_ws", "f_ra", "role_assignments", BL, True)
edge("c_items", "f_lh", "", BL, True)
edge("c_items", "f_env", "", BL, True)
edge("c_items", "f_dp", "", BL, True)
edge("c_nb", "f_nb", "", BL, True)
edge("x_nb", "f_nb", "source", BL, True)
edge("c_dpe", "f_mdp", "", BL, True)
edge("c_dpt", "f_ct", "", BL, True)
edge("c_mgmt", "azl", "gates each group", BL, True)
edge("c_repo", "a_br", "", BL, True)
edge("c_repo", "a_sc", "", BL, True)
edge("x_impl", "a_sc", "files", BL, True)
edge("c_par", "a_sc", "template vars", BL, True)
edge("c_pipes", "a_bd", "", BL, True)
edge("c_pol", "a_pol", "", BL, True)
edge("c_vg", "a_vg", "", BL, True)
edge("c_vg", "a_vgd", "", BL, True)
edge("f_ws", "f_ra")
edge("f_ws", "f_lh")
edge("f_lh", "f_env", "depends_on")
edge("f_env", "f_nb")
edge("f_lh", "f_nb")
edge("f_nb", "f_dp", "", GR, True)
edge("f_nb", "f_mdp", "", GR, True)
edge("a_repo", "a_br")
edge("a_br", "a_sc")
edge("a_sc", "a_bd")
edge("a_bd", "a_pol", "build validation")
edge("a_bd", "a_aut")
edge("a_bd", "a_vga", "pipeline ids")
edge("a_vg", "a_vga")
edge("a_sc", "a_nbf", "", GR, True)
edge("a_sc", "f_lh", "depends_on module.azdo", GR, True)
edge("f_nb", "a_vg", "ids of workspace, lakehouse, env", GR)
edge("a_bd", "a_vg", "", GR)
edge("f_env", "a_vg", "", GR)

xml = ('<mxfile host="app.diagrams.net"><diagram name="Resources and config dependencies" id="r1">'
       '<mxGraphModel dx="1400" dy="900" grid="1" gridSize="10" guides="1" tooltips="1" connect="1" '
       'arrows="1" fold="1" page="1" pageScale="1" pageWidth="1400" pageHeight="1150" math="0" shadow="0">'
       '<root><mxCell id="0"/><mxCell id="1" parent="0"/>' + "".join(cells) +
       '</root></mxGraphModel></diagram></mxfile>')
md.parseString(xml)
open(sys.argv[1], "w", encoding="utf-8").write(xml)
print("ok", len(cells))

extends Node

var api_key = "AIzaSyCGNmahIhQs_lnKtNvs_FauNH5c26zBDUs"
var model = "gemini-3.1-flash-lite-preview"
var url = "https://generativelanguage.googleapis.com/v1beta/models/%s:generateContent?key=" % model

var magic_prompt: String = """You are an expert Godot 4.4 scene builder.

The user will describe an object. Convert it into a clean, ready-to-instantiate Godot scene.

Return **ONLY** a single valid JSON object. No explanations, no markdown, no extra text.

Strict Rules:
- The root MUST be a RigidBody3D.
- The structure must have a deep, realistic hierarchy (use "children" recursively).
- Use at least 5 components in total across the whole scene. If an item has suggested complexity, you should gauge how many more components there should be..
- Use only primitive meshes: "primitive:box", "primitive:cylinder", "primitive:sphere", "primitive:capsule".
- Never add CollisionShape3D nodes.
- Use realistic proportions and structure for the object.
- Use varied materials (different shades of metal, paint, etc.).
- For lattice/tower structures, use many thin boxes and cylinders at angles.

Exact JSON schema:

{
  "object_name": string,
  "description": string,
  "node_type": "RigidBody3D",
  "mass": number,
  "components": [
    {
      "type": "MeshInstance3D",
      "mesh": "primitive:box" | "primitive:cylinder" | "primitive:sphere" | "primitive:capsule",
      "material": { "albedo_color": [r, g, b, a] },
      "position": [x, y, z],
      "rotation": [x_deg, y_deg, z_deg],
      "scale": [x, y, z]
    }
  ],
  "children": [ 
    // recursive: same structure as the object above (can contain components + children)
  ]
}
"""

@onready var http: HTTPRequest = %WebRequester

func retrieve_from_llm(user_input: String) -> Dictionary:
	var body = {
		"contents": [
			{
				"role": "user",
				"parts": [{"text": magic_prompt}]
			},
			{
				"role": "user",
				"parts": [{"text": "User description: %s" % user_input}]
			}
		]
	}

	var json_body = JSON.stringify(body)

	var headers = [
		"Content-Type: application/json"
	]

	var err = http.request(
		url + api_key,
		headers,
		HTTPClient.METHOD_POST,
		json_body
	)

	if err != OK:
		push_error("Request failed to start")
		return {"success": false}

	var result = await http.request_completed

	var response_code = result[1]
	var body_bytes = result[3]

	if response_code != 200:
		push_error("HTTP Error: " + str(response_code))
		return {"success": false}

	var json = JSON.parse_string(body_bytes.get_string_from_utf8())

	if json == null:
		push_error("Invalid JSON")
		return {"success": false}

	var reply = json["candidates"][0]["content"]["parts"][0]["text"]

	return {"success": true, "data": reply}

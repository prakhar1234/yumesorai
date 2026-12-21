"""Routes for RAD project CRUD — list, create, get, update, delete."""

import logging

from flask import Blueprint, jsonify, request

from services.rad_project_storage import (
    delete_project,
    get_project,
    list_projects,
    save_project,
    update_project,
)

logger = logging.getLogger(__name__)

rad_projects_bp = Blueprint("rad_projects", __name__)


@rad_projects_bp.route("/api/rad/projects", methods=["GET"])
def list_all():
    """List all RAD projects (summaries only)."""
    return jsonify(list_projects()), 200


@rad_projects_bp.route("/api/rad/projects", methods=["POST"])
def create():
    """Create a new RAD project."""
    data = request.get_json(silent=True)
    if data is None:
        return jsonify({"error": "Request body must be valid JSON"}), 400
    name = data.get("name", "").strip()
    if not name:
        return jsonify({"error": "Project name is required"}), 400
    project_id = save_project(data)
    project = get_project(project_id)
    return jsonify(project), 201


@rad_projects_bp.route("/api/rad/projects/<project_id>", methods=["GET"])
def get_one(project_id):
    """Get a single RAD project by ID."""
    project = get_project(project_id)
    if project is None:
        return jsonify({"error": "Project not found"}), 404
    return jsonify(project), 200


@rad_projects_bp.route("/api/rad/projects/<project_id>", methods=["PUT"])
def update(project_id):
    """Update an existing RAD project."""
    data = request.get_json(silent=True)
    if data is None:
        return jsonify({"error": "Request body must be valid JSON"}), 400
    project = update_project(project_id, data)
    if project is None:
        return jsonify({"error": "Project not found"}), 404
    return jsonify(project), 200


@rad_projects_bp.route("/api/rad/projects/<project_id>", methods=["DELETE"])
def remove(project_id):
    """Delete a RAD project by ID."""
    if delete_project(project_id):
        return jsonify({"deleted": True}), 200
    return jsonify({"error": "Project not found"}), 404

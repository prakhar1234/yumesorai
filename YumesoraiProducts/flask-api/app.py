"""Flask application factory."""

import os

from flask import Flask, jsonify
from flask_cors import CORS

from config import Config
from routes.demystify import demystify_bp
from routes.analyses import analyses_bp
from routes.sources import sources_bp
from routes.business_review import business_review_bp
from routes.program_brd import program_brd_bp
from routes.perf_eval import perf_eval_bp
from routes.cobol_run import cobol_run_bp
from routes.perf_benchmark import perf_benchmark_bp
from routes.transform import transform_bp
from routes.transform_loop import transform_loop_bp
from routes.transform_verify import transform_verify_bp
from routes.transform_fix import transform_fix_bp
from services.log_config import setup_logging


def create_app(config=None):
    """Create and configure the Flask application."""
    setup_logging()
    app = Flask(__name__)

    if config is None:
        app.config.from_object(Config)
    else:
        app.config.from_object(config)

    allowed = os.getenv("CORS_ORIGINS", "http://localhost:3000,http://localhost:3001")
    CORS(app, origins=[o.strip() for o in allowed.split(",")])

    app.register_blueprint(demystify_bp)
    app.register_blueprint(analyses_bp)
    app.register_blueprint(sources_bp)
    app.register_blueprint(business_review_bp)
    app.register_blueprint(program_brd_bp)
    app.register_blueprint(transform_bp)
    app.register_blueprint(transform_loop_bp)
    app.register_blueprint(transform_verify_bp)
    app.register_blueprint(transform_fix_bp)
    app.register_blueprint(perf_eval_bp)
    app.register_blueprint(cobol_run_bp)
    app.register_blueprint(perf_benchmark_bp)

    @app.route("/api/health", methods=["GET"])
    def health_check():
        return jsonify({"status": "healthy"}), 200

    @app.errorhandler(400)
    def bad_request(error):
        return jsonify({"error": "Bad request", "message": str(error)}), 400

    @app.errorhandler(404)
    def not_found(error):
        return jsonify({"error": "Not found", "message": str(error)}), 404

    @app.errorhandler(500)
    def internal_error(error):
        return jsonify({"error": "Internal server error", "message": str(error)}), 500

    return app


if __name__ == "__main__":
    app = create_app()
    app.run(debug=app.config.get("DEBUG", False), port=5000)

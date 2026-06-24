import requests as http_requests
from flask import Blueprint, request
from utils.response import api_error, api_success

qa_bp = Blueprint("qa", __name__, url_prefix="/api/qa")

# QA子系统地址
QA_SERVICE_URL = "http://10.4.8.241:8000"


@qa_bp.route("/ask", methods=["POST"])
def ask_question():
    """代理转发问答请求到QA子系统"""
    data = request.get_json() or {}
    question = data.get("question", "").strip()

    if not question:
        return api_error("问题不能为空", 400)

    try:
        resp = http_requests.post(
            f"{QA_SERVICE_URL}/api/qa/ask",
            json=data,
            timeout=60,
        )
        # 直接透传QA子系统的响应
        return resp.content, resp.status_code, {"Content-Type": "application/json"}
    except http_requests.exceptions.Timeout:
        return api_error("QA服务响应超时，请稍后重试", 504)
    except http_requests.exceptions.ConnectionError:
        return api_error("无法连接QA服务，请检查服务状态", 502)
    except Exception as e:
        return api_error(f"QA服务异常: {str(e)}", 500)


@qa_bp.route("/feedback", methods=["POST"])
def submit_feedback():
    """代理转发反馈请求到QA子系统"""
    data = request.get_json() or {}
    qa_log_id = data.get("qaLogId", "").strip()

    if not qa_log_id:
        return api_error("qaLogId不能为空", 400)

    try:
        resp = http_requests.post(
            f"{QA_SERVICE_URL}/api/qa/feedback",
            json=data,
            timeout=30,
        )
        return resp.content, resp.status_code, {"Content-Type": "application/json"}
    except http_requests.exceptions.Timeout:
        return api_error("QA服务响应超时", 504)
    except http_requests.exceptions.ConnectionError:
        return api_error("无法连接QA服务", 502)
    except Exception as e:
        return api_error(f"QA服务异常: {str(e)}", 500)

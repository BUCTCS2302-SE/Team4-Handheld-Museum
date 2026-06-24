from models import db, UserComment, Artifact, SensitiveWord, CommentLike
from utils.response import api_success, api_error


def _contains_sensitive_word(content):
    words = SensitiveWord.query.filter_by(status=1).all()
    for w in words:
        if w.word in content:
            return True
    return False


def get_comments_by_artifact_id(artifact_id, user_id=None):
    comments = UserComment.query.filter_by(artifact_id=artifact_id, status="approved").order_by(
        UserComment.created_at.desc()
    ).all()
    return [_attach_liked(c, user_id) for c in comments]


def get_comments_with_user_pending(artifact_id, user_id):
    approved = UserComment.query.filter_by(artifact_id=artifact_id, status="approved").order_by(
        UserComment.created_at.desc()
    ).all()
    pending = UserComment.query.filter_by(artifact_id=artifact_id, user_id=user_id, status="pending").order_by(
        UserComment.created_at.desc()
    ).all()
    return [_attach_liked(c, user_id) for c in (pending + approved)]


def _attach_liked(comment, user_id):
    d = comment.to_dict()
    if user_id:
        d["liked"] = CommentLike.query.filter_by(user_id=user_id, comment_id=comment.id).first() is not None
    else:
        d["liked"] = False
    return d


def get_all_comments():
    return UserComment.query.order_by(UserComment.created_at.desc()).all()


def add_comment(user_id, artifact_id, content, parent_id=None):
    status = "rejected" if _contains_sensitive_word(content) else "pending"
    comment = UserComment(user_id=user_id, artifact_id=artifact_id, content=content, status=status, parent_id=parent_id)
    db.session.add(comment)
    db.session.commit()
    return comment


def update_review_status(comment_id, status):
    comment = UserComment.query.get(comment_id)
    if not comment:
        return False
    comment.status = status
    from datetime import datetime
    comment.audit_time = datetime.now()
    db.session.commit()
    return True


def delete_comment(comment_id):
    comment = UserComment.query.get(comment_id)
    if not comment:
        return False
    db.session.delete(comment)
    db.session.commit()
    return True


def update_comment_content(comment_id, content):
    comment = UserComment.query.get(comment_id)
    if not comment:
        return None
    comment.content = content
    db.session.commit()
    return comment


def get_user_comments_with_artifact_info(user_id):
    comments = UserComment.query.filter_by(user_id=user_id).order_by(UserComment.created_at.desc()).all()
    result = []
    for comment in comments:
        artifact = Artifact.query.get(comment.artifact_id)
        result.append({
            "id": comment.id,
            "userId": comment.user_id,
            "artifactId": comment.artifact_id,
            "content": comment.content,
            "status": comment.status,
            "createdAt": comment.created_at.strftime("%Y-%m-%d %H:%M:%S") if comment.created_at else None,
            "artifactName": artifact.title_zh if artifact else None,
            "artifactImageUrl": artifact.image_url if artifact else None,
        })
    return result


def like_comment(user_id, comment_id):
    existing = CommentLike.query.filter_by(user_id=user_id, comment_id=comment_id).first()
    if existing:
        return api_error("已经点赞过", 400)
    like = CommentLike(user_id=user_id, comment_id=comment_id)
    db.session.add(like)
    comment = UserComment.query.get(comment_id)
    if comment:
        comment.like_count = (comment.like_count or 0) + 1
    db.session.commit()
    return api_success(True, "点赞成功")


def unlike_comment(user_id, comment_id):
    existing = CommentLike.query.filter_by(user_id=user_id, comment_id=comment_id).first()
    if not existing:
        return api_error("未点赞", 400)
    db.session.delete(existing)
    comment = UserComment.query.get(comment_id)
    if comment and comment.like_count and comment.like_count > 0:
        comment.like_count -= 1
    db.session.commit()
    return api_success(True, "取消点赞成功")


def check_comment_liked(user_id, comment_id):
    existing = CommentLike.query.filter_by(user_id=user_id, comment_id=comment_id).first()
    return api_success({"liked": existing is not None})

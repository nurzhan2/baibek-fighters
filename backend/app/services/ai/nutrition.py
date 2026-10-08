"""Суточная норма калорий и БЖУ: формула Миффлина — Сан Жеора × коэффициент активности × цель."""
from datetime import date

from app.models import Profile

MEALS = ("breakfast", "lunch", "dinner", "snack")


def age_years(birth: date, today: date) -> int:
    return today.year - birth.year - ((today.month, today.day) < (birth.month, birth.day))


def activity_factor(sessions_per_week: float) -> float:
    """Бойцовский зал: даже при 1 тренировке в неделю человек активнее «сидячего» (1.2)."""
    if sessions_per_week < 1.5:
        return 1.375
    if sessions_per_week < 2.5:
        return 1.45
    if sessions_per_week < 3.5:
        return 1.55
    if sessions_per_week < 4.5:
        return 1.65
    return 1.725


def bmr(gender: str, weight_kg: float, height_cm: float, age: int) -> float:
    return 10 * weight_kg + 6.25 * height_cm - 5 * age + (5 if gender == "m" else -161)


def calc_norm(*, gender: str | None, weight_kg: float | None, height_cm: float | None, age: int | None,
              goal: str | None, sessions_per_week: float, is_child: bool = False) -> dict:
    """Возвращает {"ready": bool, "missing": [...], "kcal", "protein", "fat", "carbs", "bmr", "factor"}.
    Без пола/веса/роста/возраста честно говорим, чего не хватает, а не подставляем «средние»."""
    missing = [k for k, v in (("gender", gender), ("weight_kg", weight_kg), ("height_cm", height_cm),
                              ("birth_date", age)) if not v]
    if missing:
        return {"ready": False, "missing": missing, "kcal": 0, "protein": 0, "fat": 0, "carbs": 0,
                "bmr": 0, "factor": 0}
    base = bmr(gender, weight_kg, height_cm, age)
    factor = activity_factor(sessions_per_week)
    tdee = base * factor
    # дефицит не больше 15% и не ниже безопасного минимума; детям дефицит не применяем вообще
    goal_k = 0.85 if goal == "lose_weight" and not is_child else 1.0
    kcal = max(tdee * goal_k, 1500 if gender == "m" else 1200)
    kcal = round(kcal / 10) * 10
    protein = round(weight_kg * (1.8 if goal != "lose_weight" else 2.0))
    fat = round(kcal * 0.25 / 9)
    carbs = max(0, round((kcal - protein * 4 - fat * 9) / 4))
    return {"ready": True, "missing": [], "kcal": int(kcal), "protein": protein, "fat": fat, "carbs": carbs,
            "bmr": round(base), "factor": factor}


def norm_for_profile(p: Profile, today: date, sessions_per_week: float) -> dict:
    return calc_norm(gender=p.gender, weight_kg=p.weight_kg, height_cm=p.height_cm,
                     age=age_years(p.birth_date, today) if p.birth_date else None, goal=p.goal,
                     sessions_per_week=sessions_per_week, is_child=p.is_child)

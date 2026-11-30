"""Prescription extraction (model output) and review (patient input) shapes."""

from typing import Literal

from pydantic import BaseModel, Field

ReadStatus = Literal["readable", "unclear", "not_present"]


class ReadField(BaseModel):
    """One value exactly as written. `text` is null when unclear or absent: never guessed."""

    text: str | None = Field(None, description="Exactly as written on the page; null if unclear or absent.")
    status: ReadStatus = Field(description="readable / unclear (hard to read) / not_present (not written)")
    confidence: float = Field(0.0, ge=0, le=1, description="Model estimate that `text` is read correctly.")


class MedicineRead(BaseModel):
    name: ReadField
    strength: ReadField
    dosage: ReadField
    frequency: ReadField
    duration: ReadField
    instructions: ReadField


class LabTestRead(BaseModel):
    name: ReadField


class FollowUpRead(BaseModel):
    when: ReadField = Field(description="Follow-up instruction as written, e.g. 'after 7 days', 'review on 6/12'.")
    date: str | None = Field(None, description="YYYY-MM-DD only if a full calendar date is written; else null.")


class PrescriptionRead(BaseModel):
    is_prescription: bool = Field(description="False if the image is not a medical prescription.")
    doctor_name: ReadField
    clinic_name: ReadField
    prescription_date: ReadField
    medicines: list[MedicineRead] = Field(default_factory=list, max_length=20)
    tests: list[LabTestRead] = Field(default_factory=list, max_length=20)
    follow_up: FollowUpRead | None = None
    other_notes: list[ReadField] = Field(default_factory=list, max_length=10)
    explanation: str = Field(
        description="2-4 short sentences in the patient's language describing what the page lists "
        "(no advice, no doses beyond what is written, mention anything unclear)."
    )


class ReportRead(BaseModel):
    """A lab/imaging report: what it is, never what the values mean."""

    is_medical_report: bool
    lab_name: ReadField
    report_date: ReadField = Field(description="As written, e.g. 01/12/2026.")
    report_date_iso: str | None = Field(None, description="YYYY-MM-DD only if a full date is written.")
    test_names: list[ReadField] = Field(default_factory=list, max_length=20)
    explanation: str = Field(description="What kind of report this is and which tests it covers. No values.")


class ItemReview(BaseModel):
    item_id: str = Field(pattern=r"^[0-9a-fA-F-]{36}$")
    action: Literal["confirm", "edit", "unclear"]
    text: str | None = Field(None, max_length=200)


class ReviewRequest(BaseModel):
    items: list[ItemReview] = Field(default_factory=list, max_length=200)
    finalize: bool = False

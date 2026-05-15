% CLINICAL DECISION SUPPORT SYSTEM
% For GNU Prolog - Complete Medical Expert System

:-dynamic patient_record/4.  % patient(ID, Name, Age, History)
:-dynamic consultation/5.     % consultation(ID, PatientID, Date, Diagnosis, Severity)

% ============================================================
% DISEASE KNOWLEDGE BASE WITH WEIGHTED SYMPTOMS
% ============================================================

disease(acute_bronchitis, 
        [cough-8, fever-6, chest_discomfort-5, fatigue-4, sputum-7],
        ['Rest and hydration', 'Bronchodilators', 'Antibiotics if bacterial'],
        high).

disease(pneumonia,
        [fever-9, cough-8, difficulty_breathing-10, chest_pain-8, chills-7, fatigue-6],
        ['Oxygen therapy if needed', 'Antibiotics', 'Hospitalization may be required'],
        critical).

disease(urinary_tract_infection,
        [painful_urination-10, frequent_urination-8, fever-6, lower_abdominal_pain-7, cloudy_urine-6],
        ['Antibiotics', 'Increased fluid intake', 'Pain relievers'],
        medium).

disease(migraine,
        [severe_headache-10, nausea-7, sensitivity_to_light-8, visual_disturbances-6, throbbing_pain-7],
        ['Dark quiet room', 'Pain relievers', 'Preventive medications if frequent'],
        medium).

disease(hypertension,
        [high_blood_pressure-10, headache-4, dizziness-3, blurred_vision-4, chest_pain-5],
        ['Lifestyle changes', 'Blood pressure medications', 'Regular monitoring'],
        high).

disease(type_2_diabetes,
        [increased_thirst-8, frequent_urination-8, fatigue-7, blurred_vision-6, slow_healing-7],
        ['Diet modification', 'Exercise', 'Blood sugar monitoring', 'Oral medications'],
        high).

disease(anemia,
        [fatigue-9, weakness-8, pale_skin-7, shortness_of_breath-6, dizziness-5, cold_hands-4],
        ['Iron supplements', 'Vitamin B12', 'Dietary changes', 'Treat underlying cause'],
        medium).

disease(strep_throat,
        [sore_throat-9, fever-7, swollen_lymph_nodes-8, pain_swallowing-8, red_spots-6],
        ['Antibiotics', 'Pain relievers', 'Rest and fluids'],
        medium).

disease(appendicitis,
        [right_lower_abdominal_pain-10, nausea-8, vomiting-7, fever-7, loss_of_appetite-9],
        ['Immediate surgery', 'Antibiotics', 'Hospitalization'],
        critical).

disease(depression,
        [persistent_sadness-9, loss_of_interest-8, fatigue-7, sleep_disturbance-7, appetite_change-6, worthlessness-8],
        ['Therapy/Counseling', 'Antidepressants', 'Support groups', 'Lifestyle changes'],
        medium).

% ============================================================
% DIAGNOSIS ENGINE
% ============================================================

member(X, [X|_]).
member(X, [_|T]) :- member(X, T).

disease_score(Disease, Symptoms, Score) :-
    disease(Disease, SymptomWeights, _, _),
    calculate_weighted_score(SymptomWeights, Symptoms, 0, Score).

calculate_weighted_score([], _, Score, Score).
calculate_weighted_score([Symptom-Weight|Rest], Symptoms, Acc, Score) :-
    (member(Symptom, Symptoms) ->
        NewAcc is Acc + Weight
    ; NewAcc is Acc),
    calculate_weighted_score(Rest, Symptoms, NewAcc, Score).

max_possible_score(Disease, MaxScore) :-
    disease(Disease, SymptomWeights, _, _),
    sum_weights(SymptomWeights, 0, MaxScore).

sum_weights([], Acc, Acc).
sum_weights([_-Weight|Rest], Acc, Sum) :-
    NewAcc is Acc + Weight,
    sum_weights(Rest, NewAcc, Sum).

diagnose(Symptoms, Diagnosis, Confidence, Urgency, Treatment) :-
    findall(Disease, disease(Disease, _, _, _), Diseases),
    evaluate_diseases(Diseases, Symptoms, [], Evaluated),
    sort_diagnoses(Evaluated, Sorted),
    Sorted = [[Diagnosis, Confidence, Urgency, Treatment]|_].

evaluate_diseases([], _, Acc, Acc).
evaluate_diseases([Disease|Rest], Symptoms, Acc, Result) :-
    disease(Disease, _, Treatment, Urgency),
    disease_score(Disease, Symptoms, RawScore),
    max_possible_score(Disease, MaxScore),
    (MaxScore > 0 ->
        Confidence is (RawScore * 100) / MaxScore
    ; Confidence is 0),
    evaluate_diseases(Rest, Symptoms, [[Disease, Confidence, Urgency, Treatment]|Acc], Result).

sort_diagnoses(List, Sorted) :-
    predsort(compare_confidence, List, Sorted).

compare_confidence(Order, [_, C1, _, _], [_, C2, _, _]) :-
    (C1 > C2 -> Order = '<' ; C1 < C2 -> Order = '>' ; Order = '=').

% ============================================================
% SAMPLE PATIENT DATA
% ============================================================

patient_record(1001, 'John Smith', 45, 'Hypertension, Seasonal allergies').
patient_record(1002, 'Mary Johnson', 32, 'None').
patient_record(1003, 'Robert Williams', 58, 'Type 2 diabetes').
patient_record(1004, 'Sarah Brown', 28, 'Asthma').

% Sample consultations
consultation(1, 1001, 1700000000, 'Hypertension', 'high').
consultation(2, 1002, 1700000100, 'Migraine', 'medium').
consultation(3, 1003, 1700000200, 'Type 2 diabetes', 'high').

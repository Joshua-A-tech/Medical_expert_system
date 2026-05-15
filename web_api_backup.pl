% ============================================================
% WEB API SERVER FOR CLINICAL EXPERT SYSTEM
% ============================================================

:- use_module(library(http/thread_httpd)).
:- use_module(library(http/http_dispatch)).
:- use_module(library(http/http_json)).
:- use_module(library(http/http_log)).
:- use_module(library(http/js_write)).
:- use_module(library(http/html_write)).

% Load your expert system
:- consult('clinical_expert.pl').

% ============================================================
% SERVER CONFIGURATION
% ============================================================

% Set port (default 8080)
get_port(Port) :-
    getenv('PORT', EnvPort),
    atom_number(EnvPort, Port), !.
get_port(8080).

% ============================================================
% STATIC FILE HANDLING - Custom implementation
% ============================================================

% Serve static files from 'static' directory
:- http_handler(root(static), serve_static_file, [prefix]).
serve_static_file(Request) :-
    memberchk(path(Path), Request),
    atom_string(PathAtom, Path),
    string_concat('static/', PathAtom, FullPath),
    (   exists_file(FullPath)
    ->  http_reply_file(FullPath, [])
    ;   http_reply_not_found([])
    ).

% Serve index.html at root
:- http_handler(root('/'), serve_index, []).
serve_index(_Request) :-
    (   exists_file('static/index.html')
    ->  http_reply_file('static/index.html', [])
    ;   reply_html_page(title('Clinical Expert System'),
                         [h1('Clinical Expert System'),
                          p('Web interface not found. Please check static files.')])
    ).

% ============================================================
% API ENDPOINTS
% ============================================================

% Health check endpoint
:- http_handler(root(health), health_handler, []).
health_handler(_Request) :-
    get_time(Now),
    format_time(atom(Time), '%Y-%m-%d %H:%M:%S', Now),
    reply_json(_{
        status: 'online',
        system: 'Clinical Expert System',
        version: '2.0',
        timestamp: Time,
        endpoints: [
            'GET  /health',
            'GET  /patients',
            'GET  /patient/{id}',
            'POST /diagnose',
            'GET  /diagnoses/common',
            'POST /patient/register',
            'GET  /history/{id}',
            'GET  /symptoms'
        ]
    }).

% List all patients
:- http_handler(root(patients), patients_handler, []).
patients_handler(_Request) :-
    findall(
        _{id: ID, name: Name, age: Age, history: History},
        patient_record(ID, Name, Age, History),
        Patients
    ),
    reply_json(_{
        status: 'success',
        count: Patients.length,
        patients: Patients
    }).

% Get single patient by ID
:- http_handler(root(patient/PatientID), patient_handler, []).
patient_handler(Request) :-
    member(path(_, [IDAtom]), Request),
    atom_number(IDAtom, PatientID),
    (   patient_record(PatientID, Name, Age, History)
    ->  reply_json(_{
            status: 'success',
            patient: _{id: PatientID, name: Name, age: Age, history: History}
        })
    ;   reply_json(_{status: 'error', message: 'Patient not found'}, [status(404)])
    ).

% Diagnose endpoint (POST)
:- http_handler(root(diagnose), diagnose_handler, [method(post)]).
diagnose_handler(Request) :-
    http_read_json_dict(Request, Data),
    
    % Extract data
    (   _{patient_id: PatientID, symptoms: Symptoms} :< Data
    ->  true
    ;   _{symptoms: Symptoms} :< Data,
        PatientID = null
    ),
    
    % Perform diagnosis
    (   (PatientID \= null, patient_record(PatientID, Name, Age, History))
    ->  diagnose(Symptoms, Diagnosis, Confidence, Urgency, Treatment),
        reply_json(_{
            status: 'success',
            patient: _{id: PatientID, name: Name, age: Age},
            diagnosis: _{ 
                condition: Diagnosis,
                confidence: Confidence,
                confidence_percent: string(Confidence),
                urgency: Urgency,
                treatment: Treatment
            }
        })
    ;   % Diagnosis without patient record
        diagnose(Symptoms, Diagnosis, Confidence, Urgency, Treatment),
        reply_json(_{
            status: 'success',
            diagnosis: _{ 
                condition: Diagnosis,
                confidence: Confidence,
                confidence_percent: string(Confidence),
                urgency: Urgency,
                treatment: Treatment
            }
        })
    ).

% Get common diagnoses (statistics)
:- http_handler(root(diagnoses/common), common_diagnoses_handler, []).
common_diagnoses_handler(Request) :-
    (   member(query(Query), Request),
        memberchk(top=N, Query),
        atom_number(N, Limit)
    ->  true
    ;   Limit = 5
    ),
    findall(Diagnosis, consultation(_, _, _, Diagnosis, _), AllDiagnoses),
    sort(AllDiagnoses, Unique),
    count_each_diagnosis(Unique, AllDiagnoses, Counted),
    predsort(compare_counts, Counted, Sorted),
    take(Limit, Sorted, TopDiagnoses),
    
    format_diagnosis_results(TopDiagnoses, Formatted),
    reply_json(_{
        status: 'success',
        top_diagnoses: Formatted
    }).

% Get patient consultation history
:- http_handler(root(history/PatientID), history_handler, []).
history_handler(Request) :-
    member(path(_, [IDAtom]), Request),
    atom_number(IDAtom, PatientID),
    findall(
        _{date: Date, diagnosis: Diagnosis, urgency: Urgency},
        consultation(_, PatientID, Date, Diagnosis, Urgency),
        History
    ),
    reply_json(_{
        status: 'success',
        patient_id: PatientID,
        consultation_count: History.length,
        history: History
    }).

% Get all available symptoms
:- http_handler(root(symptoms), symptoms_handler, []).
symptoms_handler(_Request) :-
    findall(Symptom, (
        disease(_, SymptomWeights, _, _),
        member(Symptom-_, SymptomWeights)
    ), AllSymptoms),
    sort(AllSymptoms, UniqueSymptoms),
    reply_json(_{
        status: 'success',
        symptom_count: UniqueSymptoms.length,
        symptoms: UniqueSymptoms
    }).

% Register new patient
:- http_handler(root(patient/register), register_handler, [method(post)]).
register_handler(Request) :-
    http_read_json_dict(Request, Data),
    _{patient_id: PatientID, name: Name, age: Age, history: History} :< Data,
    
    (   not(patient_record(PatientID, _, _, _))
    ->  assert(patient_record(PatientID, Name, Age, History)),
        reply_json(_{status: 'success', message: 'Patient registered successfully'})
    ;   reply_json(_{status: 'error', message: 'Patient ID already exists'}, [status(409)])
    ).

% ============================================================
% HELPER PREDICATES
% ============================================================

% Format confidence as percentage string
string(Confidence) :-
    format(atom(Str), '~2f%', [Confidence]),
    Str.

% Count occurrences of each diagnosis
count_each_diagnosis([], _, []).
count_each_diagnosis([D|Rest], All, [[D, Count]|Results]) :-
    count_occurrences(All, D, Count),
    count_each_diagnosis(Rest, All, Results).

count_occurrences([], _, 0).
count_occurrences([D|T], D, Count) :-
    count_occurrences(T, D, RestCount),
    Count is RestCount + 1.
count_occurrences([_|T], D, Count) :-
    count_occurrences(T, D, Count).

compare_counts(Order, [_, C1], [_, C2]) :-
    (C1 > C2 -> Order = '<' ; C1 < C2 -> Order = '>' ; Order = '=').

take(0, _, []).
take(_, [], []).
take(N, [H|T], [H|R]) :-
    N > 0,
    N1 is N - 1,
    take(N1, T, R).

format_diagnosis_results([], []).
format_diagnosis_results([[Diagnosis, Count]|Rest], [_{name: Diagnosis, count: Count}|FormattedRest]) :-
    format_diagnosis_results(Rest, FormattedRest).

% ============================================================
% START SERVER
% ============================================================

start_server :-
    get_port(Port),
    format('~n', []),
    format('╔════════════════════════════════════════════════════════════════╗~n'),
    format('║     CLINICAL EXPERT SYSTEM - WEB API SERVER                    ║~n'),
    format('║     Version 2.0 - Prolog Based Medical Diagnosis              ║~n'),
    format('╚════════════════════════════════════════════════════════════════╝~n'),
    format('~n'),
    format('✓ Server started successfully~n'),
    format('✓ Listening on port: ~w~n', [Port]),
    format('✓ Access API at: http://localhost:~w~n', [Port]),
    format('✓ Web interface: http://localhost:~w/~n', [Port]),
    format('~n'),
    format('Available API Endpoints:~n'),
    format('  ┌─────────────────────────────────────────────────────────────┐~n'),
    format('  │ GET  /health              - System health check             │~n'),
    format('  │ GET  /patients            - List all patients               │~n'),
    format('  │ GET  /patient/{id}        - Get patient by ID               │~n'),
    format('  │ POST /diagnose            - Submit diagnosis request        │~n'),
    format('  │ GET  /diagnoses/common    - Most common diagnoses           │~n'),
    format('  │ POST /patient/register    - Register new patient            │~n'),
    format('  │ GET  /history/{id}        - Patient consultation history    │~n'),
    format('  │ GET  /symptoms            - List all symptoms               │~n'),
    format('  └─────────────────────────────────────────────────────────────┘~n'),
    format('~n'),
    format('Press Ctrl+C to stop the server.~n~n'),
    
    % Start HTTP server
    http_server(http_dispatch, [port(Port)]).
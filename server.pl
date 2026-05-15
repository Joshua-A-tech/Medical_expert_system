:- use_module(library(http/thread_httpd)).
:- use_module(library(http/http_dispatch)).
:- use_module(library(http/http_json)).

:- consult('clinical_expert.pl').

:- http_handler(root(.), serve_static, [prefix]).
serve_static(Request) :-
    memberchk(path(Path), Request),
    atom_string(PathAtom, Path),
    (   PathAtom = ''
    ->  serve_file('static/index.html')
    ;   string_concat('static/', PathAtom, FullPath),
        serve_file(FullPath)
    ).

serve_file(File) :-
    (   exists_file(File)
    ->  http_reply_file(File, [])
    ;   http_reply_not_found([])
    ).

:- http_handler(root(health), health_handler, []).
health_handler(_Request) :-
    get_time(Now),
    format_time(atom(Time), '%Y-%m-%d %H:%M:%S', Now),
    reply_json(_{status: 'online', timestamp: Time}).

:- http_handler(root(symptoms), symptoms_handler, []).
symptoms_handler(_Request) :-
    findall(Symptom, disease(_, SymptomWeights, _, _), AllSymptoms),
    sort(AllSymptoms, Unique),
    reply_json(_{symptoms: Unique}).

:- http_handler(root(diagnose), diagnose_handler, [method(post)]).
diagnose_handler(Request) :-
    http_read_json_dict(Request, Data),
    _{symptoms: Symptoms} :< Data,
    diagnose(Symptoms, Diagnosis, Confidence, Urgency, Treatment),
    reply_json(_{diagnosis: Diagnosis, confidence: Confidence, urgency: Urgency, treatment: Treatment}).

:- http_handler(root(patients), patients_handler, []).
patients_handler(_Request) :-
    findall(_{id: ID, name: Name, age: Age, history: History}, 
            patient_record(ID, Name, Age, History), 
            Patients),
    reply_json(_{patients: Patients}).

:- http_handler(root(patient/Id), patient_handler, []).
patient_handler(Request) :-
    member(path(_, [IdAtom]), Request),
    atom_number(IdAtom, PatientID),
    (   patient_record(PatientID, Name, Age, History)
    ->  reply_json(_{patient: _{id: PatientID, name: Name, age: Age, history: History}})
    ;   reply_json(_{error: 'Not found'}, [status(404)])
    ).

:- http_handler(root(patient/register), register_handler, [method(post)]).
register_handler(Request) :-
    http_read_json_dict(Request, Data),
    _{patient_id: ID, name: Name, age: Age, history: History} :< Data,
    (   patient_record(ID, _, _, _)
    ->  reply_json(_{error: 'Patient exists'}, [status(409)])
    ;   assert(patient_record(ID, Name, Age, History)),
        reply_json(_{status: 'registered'})
    ).

start_server :-
    http_server(http_dispatch, [port(8080)]),
    format('Server at http://localhost:8080~n').

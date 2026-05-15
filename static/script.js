const API_URL = 'http://localhost:8080';
let selectedSymptoms = new Set();

function switchTab(tabName) {
    document.querySelectorAll('.tab-content').forEach(tab => {
        tab.classList.remove('active');
    });
    document.querySelectorAll('.tab-btn').forEach(btn => {
        btn.classList.remove('active');
    });
    document.getElementById(`${tabName}-tab`).classList.add('active');
    event.target.classList.add('active');
    
    if (tabName === 'patients') {
        loadPatients();
    } else if (tabName === 'statistics') {
        loadStatistics();
    } else if (tabName === 'diagnosis') {
        loadSymptoms();
    }
}

async function loadSymptoms() {
    try {
        const response = await fetch(`${API_URL}/symptoms`);
        const data = await response.json();
        const symptomsGrid = document.getElementById('symptoms-grid');
        symptomsGrid.innerHTML = '';
        data.symptoms.forEach(symptom => {
            const chip = document.createElement('div');
            chip.className = 'symptom-chip';
            chip.textContent = symptom.replace(/_/g, ' ');
            chip.onclick = () => toggleSymptom(symptom, chip);
            symptomsGrid.appendChild(chip);
        });
    } catch (error) {
        document.getElementById('symptoms-grid').innerHTML = 
            '<div class="error">Error loading symptoms. Make sure the server is running.</div>';
    }
}

function toggleSymptom(symptom, element) {
    if (selectedSymptoms.has(symptom)) {
        selectedSymptoms.delete(symptom);
        element.classList.remove('selected');
    } else {
        selectedSymptoms.add(symptom);
        element.classList.add('selected');
    }
    document.getElementById('symptoms-text').value = Array.from(selectedSymptoms).join(', ');
}

async function performDiagnosis() {
    const patientId = document.getElementById('patient-id').value;
    const symptomsText = document.getElementById('symptoms-text').value;
    
    let symptoms = [];
    if (symptomsText.trim()) {
        symptoms = symptomsText.split(',').map(s => s.trim().toLowerCase());
    } else if (selectedSymptoms.size > 0) {
        symptoms = Array.from(selectedSymptoms);
    } else {
        alert('Please enter or select at least one symptom');
        return;
    }
    
    const requestBody = patientId ? 
        { patient_id: parseInt(patientId), symptoms: symptoms } :
        { symptoms: symptoms };
    
    document.getElementById('diagnosis-result').innerHTML = 
        '<div class="loading">🔬 Analyzing symptoms...</div>';
    document.getElementById('diagnosis-result').style.display = 'block';
    
    try {
        const response = await fetch(`${API_URL}/diagnose`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(requestBody)
        });
        const result = await response.json();
        displayDiagnosisResult(result);
    } catch (error) {
        document.getElementById('diagnosis-result').innerHTML = 
            '<div class="error">Error connecting to server. Make sure the Prolog server is running.</div>';
    }
}

function displayDiagnosisResult(result) {
    const diagnosis = result.diagnosis;
    const urgencyClass = `urgency-${diagnosis.urgency}`;
    
    let html = `
        <h3>🔬 Diagnosis Results</h3>
        <div class="diagnosis">🏥 ${diagnosis.condition.toUpperCase()}</div>
        <div class="confidence">📊 Confidence: ${diagnosis.confidence_percent}</div>
        <div class="${urgencyClass}">⚠️ Urgency Level: ${diagnosis.urgency.toUpperCase()}</div>
        <div style="margin-top: 15px;">
            <strong>💊 Recommended Treatment:</strong>
            <ul>
                ${diagnosis.treatment.map(t => `<li>${t}</li>`).join('')}
            </ul>
        </div>
    `;
    
    if (result.patient) {
        html += `
            <div style="margin-top: 15px; padding-top: 15px; border-top: 1px solid #ddd;">
                <strong>👤 Patient:</strong> ${result.patient.name} (Age: ${result.patient.age})
            </div>
        `;
    }
    
    document.getElementById('diagnosis-result').innerHTML = html;
}

async function loadPatients() {
    document.getElementById('patients-list').innerHTML = '<div class="loading">Loading patients...</div>';
    try {
        const response = await fetch(`${API_URL}/patients`);
        const data = await response.json();
        let html = '';
        data.patients.forEach(patient => {
            html += `
                <div class="patient-card" onclick="viewPatientHistory(${patient.id})">
                    <h4>${patient.name}</h4>
                    <p>ID: ${patient.id} | Age: ${patient.age}</p>
                    <p>History: ${patient.history || 'None'}</p>
                </div>
            `;
        });
        document.getElementById('patients-list').innerHTML = html || '<p>No patients found.</p>';
    } catch (error) {
        document.getElementById('patients-list').innerHTML = 
            '<div class="error">Error loading patients. Make sure the server is running.</div>';
    }
}

async function viewPatientHistory(patientId) {
    try {
        const response = await fetch(`${API_URL}/history/${patientId}`);
        const data = await response.json();
        let html = `<h3>Consultation History for Patient ${patientId}</h3>`;
        if (data.history && data.history.length > 0) {
            data.history.forEach(record => {
                html += `
                    <div class="patient-card">
                        <p>📅 Date: ${new Date(record.date * 1000).toLocaleString()}</p>
                        <p>🏥 Diagnosis: ${record.diagnosis}</p>
                        <p>⚠️ Urgency: ${record.urgency}</p>
                    </div>
                `;
            });
        } else {
            html += '<p>No consultation history found.</p>';
        }
        document.getElementById('patients-list').innerHTML = html;
    } catch (error) {
        document.getElementById('patients-list').innerHTML = 
            '<div class="error">Error loading history</div>';
    }
}

async function loadStatistics() {
    try {
        const healthResponse = await fetch(`${API_URL}/health`);
        const healthData = await healthResponse.json();
        document.getElementById('system-status').innerHTML = 
            `<span style="color: #28a745;">✓ ${healthData.status}</span>`;
    } catch (error) {
        document.getElementById('system-status').innerHTML = 
            '<span style="color: #dc3545;">✗ Offline</span>';
    }
    
    try {
        const patientsResponse = await fetch(`${API_URL}/patients`);
        const patientsData = await patientsResponse.json();
        document.getElementById('total-patients').textContent = patientsData.count || 0;
    } catch (error) {
        document.getElementById('total-patients').textContent = '?';
    }
    
    try {
        const diagnosesResponse = await fetch(`${API_URL}/diagnoses/common?top=5`);
        const diagnosesData = await diagnosesResponse.json();
        let html = '';
        if (diagnosesData.top_diagnoses && diagnosesData.top_diagnoses.length > 0) {
            diagnosesData.top_diagnoses.forEach(d => {
                html += `
                    <div class="diagnosis-item">
                        <span class="diagnosis-name">${d.name}</span>
                        <span class="diagnosis-count">${d.count} cases</span>
                    </div>
                `;
            });
        } else {
            html = '<p>No diagnosis data available yet.</p>';
        }
        document.getElementById('common-diagnoses').innerHTML = html;
        document.getElementById('total-consultations').textContent = 
            diagnosesData.top_diagnoses?.reduce((sum, d) => sum + d.count, 0) || 0;
    } catch (error) {
        document.getElementById('common-diagnoses').innerHTML = 
            '<div class="error">Error loading statistics</div>';
    }
}

async function registerPatient() {
    const patientId = document.getElementById('reg-patient-id').value;
    const name = document.getElementById('patient-name').value;
    const age = document.getElementById('patient-age').value;
    const history = document.getElementById('patient-history').value;
    
    if (!patientId || !name || !age) {
        alert('Please fill in all required fields (ID, Name, Age)');
        return;
    }
    
    const requestBody = {
        patient_id: parseInt(patientId),
        name: name,
        age: parseInt(age),
        history: history || ''
    };
    
    try {
        const response = await fetch(`${API_URL}/patient/register`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(requestBody)
        });
        const result = await response.json();
        if (response.ok) {
            document.getElementById('register-result').innerHTML = 
                '<div class="success">✓ Patient registered successfully!</div>';
            document.getElementById('reg-patient-id').value = '';
            document.getElementById('patient-name').value = '';
            document.getElementById('patient-age').value = '';
            document.getElementById('patient-history').value = '';
            loadPatients();
        } else {
            document.getElementById('register-result').innerHTML = 
                `<div class="error">✗ ${result.message}</div>`;
        }
    } catch (error) {
        document.getElementById('register-result').innerHTML = 
            '<div class="error">Error connecting to server</div>';
    }
}

document.addEventListener('DOMContentLoaded', () => {
    loadSymptoms();
    loadStatistics();
});

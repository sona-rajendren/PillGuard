# 💊 PillGuard — Connected Chronic Care & Medication Safety

PillGuard is a connected healthcare application designed to support medication management, patient monitoring, and communication between doctors, patients, and caregivers.

The project combines a React web application and a Flutter mobile application, powered by a shared Node.js backend and MongoDB database.

## 🌟 Project Overview

PillGuard aims to make medication management and chronic care more organised through a connected digital platform.

### Applications

- 🌐 **Web Application:** React.js with Vite.
- 📱 **Mobile Application:** Flutter.
- ⚙️ **Backend:** Node.js and Express.js.
- 🗄️ **Database:** MongoDB.

## ✨ Key Features

- **Patient Management** — Organise patient information.
- **Medication Management** — Manage prescriptions and medication details.
- **Dose Tracking** — Monitor medication schedules and dose records.
- **Patient Monitoring** — Support healthcare monitoring workflows.
- **Doctor Support** — Facilitate doctor-related care workflows.
- **Caregiver Support** — Connect caregivers with patient care activities.
- **Alerts & Notifications** — Support medication reminders and alerts.
- **AI Integration** — Support AI-assisted healthcare checks.

*Features depend on the implemented application modules and backend integration.*

## 🛠️ Technology Stack

| Category | Technologies |
|---|---|
| Web Frontend | React.js, Vite, JavaScript |
| Mobile Frontend | Flutter, Dart |
| Backend | Node.js, Express.js |
| Database | MongoDB |
| API | REST API |
| Web Deployment | Vercel |
| Version Control | Git, GitHub |

## 📁 Project Structure

```text
PillGuard/
│
├── frontend/                 # React Web Application
│   ├── public/
│   ├── src/
│   ├── index.html
│   └── package.json
│
├── mobile/                   # Flutter Mobile Application
│   ├── android/
│   ├── ios/
│   ├── lib/
│   └── pubspec.yaml
│
├── backend/                  # Express REST API
│   ├── src/
│   └── package.json
│
├── .gitignore
└── README.md
```

## ⚙️ Getting Started

### Prerequisites

Install the following:

- Node.js and npm
- Flutter SDK
- Android Studio or VS Code
- MongoDB Community Server
- Git

### 1. Clone the Repository

```bash
git clone https://github.com/sona-rajendren/PillGuard.git
cd PillGuard
```

### 2. Backend Setup

```bash
cd backend
npm install
```

Configure your backend `.env` file with the required database connection string and application secrets.

Start the backend:

```bash
npm run dev
```

### 3. Web Application Setup

Open another terminal:

```bash
cd frontend
npm install
```

Create a `.env` file inside `frontend`:

```env
VITE_API_URL=http://localhost:5000/api
```

Start the React application:

```bash
npm run dev
```

### 4. Flutter Mobile Application Setup

Open another terminal:

```bash
cd mobile
```

Install Flutter dependencies:

```bash
flutter pub get
```

Check your Flutter environment:

```bash
flutter doctor
```

Run the mobile application:

```bash
flutter run
```

Make sure the mobile application is configured to connect to the backend API.

## 🚀 Deployment

### Web Application

The React web application can be deployed using Vercel.

1. Connect your GitHub repository to Vercel.
2. Set the root directory to `frontend`.
3. Select Vite as the framework.
4. Set the build command to `npm run build`.
5. Set the output directory to `dist`.
6. Configure the production API environment variable.
7. Deploy.

### Mobile Application

Build an Android release APK using:

```bash
flutter build apk --release
```

The mobile application requires a reachable backend API for live data and authentication.

### Backend & Database

The Express backend requires separate hosting, and the production application requires a cloud-accessible MongoDB database.

## 🔐 Environment Variables

Keep sensitive credentials in environment files and hosting-provider environment settings.

Never commit `.env` files, passwords, database credentials, or private API keys to GitHub.

## 🎯 Project Objective

To develop a connected healthcare platform that brings together web and mobile technologies to support medication safety, patient monitoring, and chronic care management.

## 👩‍💻 Developer

**Sona Rajendren**

MCA Student | Full Stack Development | AI/ML | Data Analytics

---
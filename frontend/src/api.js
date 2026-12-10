import axios from 'axios';

const getBaseURL = () => {
  const custom = localStorage.getItem('serverUrl');
  if (custom) return custom.endsWith('/api') ? custom : `${custom.replace(/\/+$/, '')}/api`;
  return import.meta.env.VITE_API_URL || (import.meta.env.DEV ? 'http://localhost:5000/api' : '/api');
};

const api = axios.create();

api.interceptors.request.use((c) => {
  c.baseURL = getBaseURL();
  const t = localStorage.getItem('token');
  if (t) c.headers.Authorization = `Bearer ${t}`;
  return c;
});

api.interceptors.response.use((r) => r, (e) => {
  if (e.response?.status === 401 && localStorage.getItem('token')) {
    localStorage.removeItem('token');
    localStorage.removeItem('user');
    window.location.href = '/login';
  }
  return Promise.reject(e);
});

export const setServerUrl = (url) => {
  if (!url) {
    localStorage.removeItem('serverUrl');
  } else {
    let u = url.trim().replace(/\/+$/, '');
    if (!u.startsWith('http://') && !u.startsWith('https://')) u = `http://${u}`;
    if (!u.endsWith('/api')) u = `${u}/api`;
    localStorage.setItem('serverUrl', u);
  }
};

export const getServerUrl = () => localStorage.getItem('serverUrl') || getBaseURL();

export const errMsg = (e) => e.response?.data?.message || e.message;
export default api;

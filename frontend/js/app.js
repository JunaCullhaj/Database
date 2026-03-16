const apiBase = "http://localhost:4000/api";

const state = {
  token: null,
  user: null,
  activeView: "users",
};

const elements = {
  loginCard: document.getElementById("loginCard"),
  loginForm: document.getElementById("loginForm"),
  loginMessage: document.getElementById("loginMessage"),
  views: document.getElementById("views"),
  userInfo: document.getElementById("userInfo"),
  sidebar: document.getElementById("sidebar"),
  modal: document.getElementById("modal"),
  modalTitle: document.getElementById("modalTitle"),
  modalBody: document.getElementById("modalBody"),
  btnNewUser: document.getElementById("btnNewUser"),
  btnNewRole: document.getElementById("btnNewRole"),
  usersTableContainer: document.getElementById("usersTableContainer"),
  rolesTableContainer: document.getElementById("rolesTableContainer"),
  permissionsTableContainer: document.getElementById("permissionsTableContainer"),
  logsTableContainer: document.getElementById("logsTableContainer"),
};

function setAuthToken(token) {
  state.token = token;
  localStorage.setItem("hr_token", token);
}

function getAuthToken() {
  return localStorage.getItem("hr_token");
}

function clearAuth() {
  state.token = null;
  state.user = null;
  localStorage.removeItem("hr_token");
}

async function apiFetch(path, options = {}) {
  const headers = options.headers || {};
  if (state.token) {
    headers["Authorization"] = `Bearer ${state.token}`;
  }

  const res = await fetch(`${apiBase}${path}`, {
    ...options,
    headers: {
      "Content-Type": "application/json",
      ...headers,
    },
  });

  if (!res.ok) {
    const body = await res.json().catch(() => null);
    const message = body?.error?.message || res.statusText;
    throw new Error(message);
  }

  return res.json();
}

function showMessage(element, message, isError = false) {
  element.textContent = message;
  element.style.color = isError ? "var(--danger)" : "var(--muted)";
  setTimeout(() => {
    element.textContent = "";
  }, 4500);
}

function setView(viewName) {
  state.activeView = viewName;
  document.querySelectorAll(".view").forEach((section) => {
    section.classList.toggle("hidden", section.id !== `view-${viewName}`);
  });
  document.querySelectorAll(".nav-btn").forEach((btn) => {
    btn.classList.toggle("active", btn.dataset.view === viewName);
  });

  if (viewName === "users") {
    loadUsers();
  } else if (viewName === "roles") {
    loadRoles();
  } else if (viewName === "permissions") {
    loadPermissions();
  } else if (viewName === "logs") {
    loadLogs();
  }
}

function setUserInfo(user) {
  state.user = user;
  elements.userInfo.textContent = `${user.username} • ${user.email}`;
}

async function handleLogin(event) {
  event.preventDefault();
  const form = event.target;
  const formData = Object.fromEntries(new FormData(form).entries());

  try {
    const data = await apiFetch("/auth/login", {
      method: "POST",
      body: JSON.stringify(formData),
    });

    setAuthToken(data.token);
    setUserInfo(data.user);
    elements.loginCard.classList.add("hidden");
    elements.views.classList.remove("hidden");
    setView(state.activeView);
  } catch (err) {
    showMessage(elements.loginMessage, err.message, true);
  }
}

function buildTable(headers, rows) {
  const template = document.getElementById("tableTemplate");
  const table = template.content.firstElementChild.cloneNode(true);

  const thead = table.querySelector("thead");
  const tbody = table.querySelector("tbody");

  const headerRow = document.createElement("tr");
  headers.forEach((h) => {
    const th = document.createElement("th");
    th.textContent = h.label;
    headerRow.appendChild(th);
  });
  thead.appendChild(headerRow);

  rows.forEach((row) => {
    const tr = document.createElement("tr");
    headers.forEach((h) => {
      const td = document.createElement("td");
      td.textContent = row[h.key] ?? "";
      tr.appendChild(td);
    });
    tbody.appendChild(tr);
  });

  return table;
}

async function loadUsers() {
  try {
    const { users } = await apiFetch("/users");
    const headers = [
      { label: "ID", key: "user_id" },
      { label: "Username", key: "username" },
      { label: "Email", key: "email" },
      { label: "Name", key: "first_name" },
      { label: "Last", key: "last_name" },
      { label: "Active", key: "is_active" },
    ];
    elements.usersTableContainer.innerHTML = "";
    elements.usersTableContainer.appendChild(buildTable(headers, users));
  } catch (err) {
    elements.usersTableContainer.innerHTML = `<div class="message">${err.message}</div>`;
  }
}

async function loadRoles() {
  try {
    const { roles } = await apiFetch("/roles");
    const headers = [
      { label: "ID", key: "role_id" },
      { label: "Role", key: "role_name" },
      { label: "Description", key: "description" },
    ];
    elements.rolesTableContainer.innerHTML = "";
    elements.rolesTableContainer.appendChild(buildTable(headers, roles));
  } catch (err) {
    elements.rolesTableContainer.innerHTML = `<div class="message">${err.message}</div>`;
  }
}

async function loadPermissions() {
  try {
    const { permissions } = await apiFetch("/permissions");
    const headers = [
      { label: "ID", key: "permission_id" },
      { label: "Permission", key: "permission_name" },
      { label: "Description", key: "description" },
    ];
    elements.permissionsTableContainer.innerHTML = "";
    elements.permissionsTableContainer.appendChild(buildTable(headers, permissions));
  } catch (err) {
    elements.permissionsTableContainer.innerHTML = `<div class="message">${err.message}</div>`;
  }
}

async function loadLogs() {
  try {
    const { logs } = await apiFetch("/logs?limit=50");
    const headers = [
      { label: "ID", key: "log_id" },
      { label: "User", key: "user_id" },
      { label: "Action", key: "action_type" },
      { label: "Table", key: "table_affected" },
      { label: "When", key: "timestamp" },
    ];
    elements.logsTableContainer.innerHTML = "";
    elements.logsTableContainer.appendChild(buildTable(headers, logs));
  } catch (err) {
    elements.logsTableContainer.innerHTML = `<div class="message">${err.message}</div>`;
  }
}

function openModal(title, content) {
  elements.modalTitle.textContent = title;
  elements.modalBody.innerHTML = "";
  elements.modalBody.appendChild(content);
  elements.modal.classList.remove("hidden");
  elements.modal.setAttribute("aria-hidden", "false");
}

function closeModal() {
  elements.modal.classList.add("hidden");
  elements.modal.setAttribute("aria-hidden", "true");
}

function createFormField(labelText, name, type = "text", value = "") {
  const wrapper = document.createElement("label");
  wrapper.textContent = labelText;
  const input = document.createElement("input");
  input.name = name;
  input.type = type;
  input.value = value;
  wrapper.appendChild(input);
  return wrapper;
}

function wireModalClose() {
  elements.modal.addEventListener("click", (evt) => {
    if (evt.target.dataset.close) {
      closeModal();
    }
  });
}

async function showCreateUserModal() {
  const form = document.createElement("form");
  form.appendChild(createFormField("Username", "username"));
  form.appendChild(createFormField("Email", "email", "email"));
  form.appendChild(createFormField("Password", "password", "password"));
  form.appendChild(createFormField("First Name", "first_name"));
  form.appendChild(createFormField("Last Name", "last_name"));
  const submit = document.createElement("button");
  submit.className = "btn";
  submit.textContent = "Create user";
  form.appendChild(submit);

  form.addEventListener("submit", async (event) => {
    event.preventDefault();
    const data = Object.fromEntries(new FormData(form).entries());
    try {
      await apiFetch("/users", { method: "POST", body: JSON.stringify(data) });
      closeModal();
      loadUsers();
    } catch (err) {
      showMessage(elements.loginMessage, err.message, true);
    }
  });

  openModal("Create User", form);
}

async function showCreateRoleModal() {
  const form = document.createElement("form");
  form.appendChild(createFormField("Role name", "role_name"));
  form.appendChild(createFormField("Description", "description"));
  const submit = document.createElement("button");
  submit.className = "btn";
  submit.textContent = "Create role";
  form.appendChild(submit);

  form.addEventListener("submit", async (event) => {
    event.preventDefault();
    const data = Object.fromEntries(new FormData(form).entries());
    try {
      await apiFetch("/roles", { method: "POST", body: JSON.stringify(data) });
      closeModal();
      loadRoles();
    } catch (err) {
      showMessage(elements.loginMessage, err.message, true);
    }
  });

  openModal("Create Role", form);
}

function setupNavigation() {
  elements.sidebar.addEventListener("click", (evt) => {
    const btn = evt.target.closest(".nav-btn");
    if (!btn) return;
    setView(btn.dataset.view);
  });

  elements.btnNewUser.addEventListener("click", () => showCreateUserModal());
  elements.btnNewRole.addEventListener("click", () => showCreateRoleModal());
}

function restoreSession() {
  const token = getAuthToken();
  if (!token) {
    return;
  }
  state.token = token;
  // We don't have user info stored in localStorage, so just show dashboard
  elements.loginCard.classList.add("hidden");
  elements.views.classList.remove("hidden");
  setView(state.activeView);
}

function init() {
  wireModalClose();
  elements.loginForm.addEventListener("submit", handleLogin);
  setupNavigation();
  restoreSession();
}

init();

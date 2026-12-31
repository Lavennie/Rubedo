/* Rubedo.exe: finds the installed Python and starts rubedo.pyw (the loading screen) without a console.
   It contains no Python and does nothing else. Build it with build.sh. */
#ifndef UNICODE
#define UNICODE
#define _UNICODE
#endif
#include <windows.h>
#include <wchar.h>

#define LONGEST 32768

static int is_file(const wchar_t *path) {
    DWORD a = GetFileAttributesW(path);
    return a != INVALID_FILE_ATTRIBUTES && !(a & FILE_ATTRIBUTE_DIRECTORY);
}

/* what follows the program's own name on the command line, quoting untouched */
static const wchar_t *arguments(void) {
    const wchar_t *c = GetCommandLineW();
    int quoted = 0;
    while (*c && (quoted || (*c != L' ' && *c != L'\t'))) {
        if (*c == L'"') quoted = !quoted;
        c++;
    }
    while (*c == L' ' || *c == L'\t') c++;
    return c;
}

static int start(const wchar_t *python, const wchar_t *option, const wchar_t *folder) {
    static wchar_t line[LONGEST];
    STARTUPINFOW si = { sizeof si };
    PROCESS_INFORMATION pi;
    int n = _snwprintf(line, LONGEST - 1, L"\"%ls\" %ls\"%ls\\rubedo.pyw\" %ls",
                       python, option, folder, arguments());
    if (n < 0 || n >= LONGEST - 1) return 0;
    if (!CreateProcessW(python, line, NULL, NULL, FALSE, 0, NULL, folder, &si, &pi)) return 0;
    AllowSetForegroundWindow(pi.dwProcessId);   /* so the loading screen may come to the front */
    CloseHandle(pi.hThread);
    CloseHandle(pi.hProcess);
    return 1;
}

/* a program from PATH or the Windows folder, never from the folder Rubedo happens to be in */
static int find(const wchar_t *name, wchar_t *out) {
    static wchar_t places[LONGEST], windows[MAX_PATH];
    DWORD n = GetEnvironmentVariableW(L"PATH", places, LONGEST);
    if (n && n < LONGEST && SearchPathW(places, name, NULL, LONGEST, out, NULL)) return 1;
    n = GetWindowsDirectoryW(windows, MAX_PATH);
    return n && n < MAX_PATH && SearchPathW(windows, name, NULL, LONGEST, out, NULL);
}

int WINAPI wWinMain(HINSTANCE instance, HINSTANCE previous, PWSTR cmd, int show) {
    static wchar_t folder[LONGEST], script[LONGEST], python[LONGEST];
    DWORD n = GetModuleFileNameW(NULL, folder, LONGEST);
    wchar_t *slash = n && n < LONGEST ? wcsrchr(folder, L'\\') : NULL;
    if (slash) *slash = 0;
    _snwprintf(script, LONGEST - 1, L"%ls\\rubedo.pyw", folder);
    if (!slash || !is_file(script)) {
        MessageBoxW(NULL, L"rubedo.pyw is missing.\n\nKeep Rubedo.exe in the Rubedo folder. To start it from "
                    L"somewhere else, make a shortcut to it.", L"Rubedo", MB_ICONERROR);
        return 1;
    }
    if (find(L"pyw.exe", python) && start(python, L"-3 ", folder)) return 0;
    if (find(L"pythonw.exe", python) && start(python, L"", folder)) return 0;
    _snwprintf(python, LONGEST - 1, L"%ls\\.venv\\Scripts\\pythonw.exe", folder);
    if (is_file(python) && start(python, L"", folder)) return 0;
    if (MessageBoxW(NULL, L"Python was not found.\n\nInstall 64-bit Python 3.10 or newer from python.org, "
                    L"then start Rubedo again.\n\nOpen the download page now?", L"Rubedo",
                    MB_ICONWARNING | MB_YESNO) == IDYES)
        ShellExecuteW(NULL, L"open", L"https://www.python.org/downloads/windows/", NULL, NULL, SW_SHOWNORMAL);
    return 1;
}

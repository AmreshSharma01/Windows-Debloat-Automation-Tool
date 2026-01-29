# Windows Debloat Automation Tool

A PowerShell and Batch-based automation tool that safely removes Windows and OEM preinstalled bloatware to improve system performance, responsiveness, and overall usability on Windows 10 and Windows 11 devices.

Designed for technicians, IT support staff, and power users who need a repeatable, secure, and technician-safe way to optimize Windows systems.

---

## Features

- Automatically runs PowerShell with **Administrator privileges** via batch launcher  
- **Creates a Windows System Restore Point automatically before making any changes**  
- Removes common Windows built-in bloat apps and OEM preinstalled software  
- Supports multiple laptop and desktop OEMs  
- Uses automated detection logic for installed apps  
- One-click execution using a `.bat` file  
- Designed to avoid removal of critical Windows system components  
- Improves boot time and overall system responsiveness  

---

## Tech Stack

- PowerShell (.ps1)  
- Windows Batch scripting (.bat)  
- Windows 10 / Windows 11  

---

## How It Works

1. The batch file automatically launches PowerShell in **Administrator mode**  
2. A **system restore point is created automatically** to ensure rollback safety  
3. The PowerShell script scans the system for Windows built-in apps and OEM software  
4. Identified bloatware is removed using safe, controlled logic  
5. Core Windows system components remain untouched  

---

## Installation & Usage

### Recommended Method (Batch File – Auto Admin)

1. Download or clone the repository  
2. Extract all files to a local folder (for example: Desktop)  
3. Double-click the `.bat` file  
4. When prompted by Windows UAC, select **Yes**  
5. The script runs automatically with administrative privileges  

No manual PowerShell elevation or restore point creation is required.

---

## Safety Notes

- Administrator access is required and handled automatically  
- A system restore point is created before any changes are applied  
- The script does **not** remove critical Windows system components  
- Designed for stability and repeatable technician use  
- Suitable for personal systems, lab machines, and technician-led optimizations  

---

## Use Cases

- New PC and laptop setup  
- Performance optimization for slow systems  
- Removal of OEM trialware and unnecessary Windows apps  
- IT support and repair workflows  
- Device preparation for end users  

---

## Disclaimer

This project is provided as-is.  
Review the script before execution, especially in managed or enterprise environments.

---

## Author

Amresh Sharma

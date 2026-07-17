import React from "react";
import Sidebar from "./Sidebar";
import Navbar from "./Navbar";

export default function Shell({ children }) {
  return (
    <div className="app-container">
      <Sidebar />
      <div className="main-content">
        <Navbar />
        <div className="dashboard-body">
          {children}
        </div>
      </div>
    </div>
  );
}

'use client';

import { createContext, useContext, useState, useEffect, type ReactNode } from 'react';

interface TestingModeContextValue {
  testingMode: boolean;
  setTestingMode: (v: boolean) => void;
}

const TestingModeContext = createContext<TestingModeContextValue>({
  testingMode: false,
  setTestingMode: () => {},
});

const STORAGE_KEY = 'yumesorai_testing_mode';

export function TestingModeProvider({ children }: { children: ReactNode }) {
  const [testingMode, setTestingMode] = useState(false);

  // Hydrate from localStorage on mount (avoids SSR mismatch)
  useEffect(() => {
    setTestingMode(localStorage.getItem(STORAGE_KEY) === 'true');
  }, []);

  // Sync to localStorage on change
  useEffect(() => {
    localStorage.setItem(STORAGE_KEY, String(testingMode));
  }, [testingMode]);

  return (
    <TestingModeContext.Provider value={{ testingMode, setTestingMode }}>
      {children}
    </TestingModeContext.Provider>
  );
}

export function useTestingMode() {
  return useContext(TestingModeContext);
}

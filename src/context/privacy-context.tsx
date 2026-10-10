import React, { createContext, useContext, useEffect, useState, useCallback } from 'react';
import { AppState, AppStateStatus } from 'react-native';
import { StorageService } from '@/services/storage';

export type IncognitoEffectMode = 'activate' | 'deactivate';

interface PrivacyContextType {
  privacyProtection: boolean;
  setPrivacyProtection: (enabled: boolean) => Promise<void>;
  isOverlayVisible: boolean;
  isIncognito: boolean;
  setIncognito: (enabled: boolean) => Promise<void>;
  toggleIncognito: () => Promise<boolean>;
  incognitoEffect: IncognitoEffectMode | null;
  dismissIncognitoEffect: () => void;
  showActivationEffect: boolean;
  dismissActivationEffect: () => void;
}

const PrivacyContext = createContext<PrivacyContextType | null>(null);

export function PrivacyProvider({ children }: { children: React.ReactNode }) {
  const [privacyProtection, setPrivacyProtectionState] = useState<boolean>(true);
  const [isOverlayVisible, setIsOverlayVisible] = useState<boolean>(false);
  const [isIncognito, setIsIncognitoState] = useState<boolean>(false);
  const [incognitoEffect, setIncognitoEffect] = useState<IncognitoEffectMode | null>(null);

  useEffect(() => {
    let isMounted = true;
    Promise.all([
      StorageService.getPrivacyProtection(),
      StorageService.getIncognito(),
    ]).then(([privacyEnabled, incognitoEnabled]) => {
      if (isMounted) {
        setPrivacyProtectionState(privacyEnabled);
        setIsIncognitoState(incognitoEnabled);
      }
    });
    return () => {
      isMounted = false;
    };
  }, []);

  const dismissIncognitoEffect = useCallback(() => {
    setIncognitoEffect(null);
  }, []);

  const dismissActivationEffect = useCallback(() => {
    setIncognitoEffect(null);
  }, []);

  const setPrivacyProtection = useCallback(async (enabled: boolean) => {
    setPrivacyProtectionState(enabled);
    if (!enabled) {
      setIsOverlayVisible(false);
    }
    await StorageService.setPrivacyProtection(enabled);
  }, []);

  const setIncognito = useCallback(async (enabled: boolean) => {
    setIsIncognitoState(enabled);
    setIncognitoEffect(enabled ? 'activate' : 'deactivate');
    await StorageService.setIncognito(enabled);
  }, []);

  const toggleIncognito = useCallback(async (): Promise<boolean> => {
    const next = !isIncognito;
    setIsIncognitoState(next);
    setIncognitoEffect(next ? 'activate' : 'deactivate');
    await StorageService.setIncognito(next);
    return next;
  }, [isIncognito]);

  useEffect(() => {
    const handleAppStateChange = (nextAppState: AppStateStatus) => {
      if (!privacyProtection) {
        setIsOverlayVisible(false);
        return;
      }

      // 'inactive' on iOS triggered when swiping up for App Switcher
      // 'background' triggered when leaving the app
      if (nextAppState === 'inactive' || nextAppState === 'background') {
        setIsOverlayVisible(true);
      } else if (nextAppState === 'active') {
        setIsOverlayVisible(false);
      }
    };

    const subscription = AppState.addEventListener('change', handleAppStateChange);

    return () => {
      subscription.remove();
    };
  }, [privacyProtection]);

  return (
    <PrivacyContext.Provider
      value={{
        privacyProtection,
        setPrivacyProtection,
        isOverlayVisible,
        isIncognito,
        setIncognito,
        toggleIncognito,
        incognitoEffect,
        dismissIncognitoEffect,
        showActivationEffect: incognitoEffect === 'activate',
        dismissActivationEffect,
      }}
    >
      {children}
    </PrivacyContext.Provider>
  );
}

export function usePrivacy() {
  const context = useContext(PrivacyContext);
  if (!context) {
    throw new Error('usePrivacy must be used within a PrivacyProvider');
  }
  return context;
}

function pk = alcohol_peak_adc(C, dil, mq, Rs_of_C, adc_of_Rs, dt)
% Highest ADC reading during and after a 5 s blow (warm sensor, no noise). Added Dec 2026.
    Ce = 0; pk = 0;
    for k = 1:round(20/dt)
        Ci = C*dil*(k*dt < 5);
        tau = mq.tauUp; if Ci < Ce, tau = mq.tauDn; end
        Ce = Ce + dt/tau*(Ci - Ce);
        pk = max(pk, adc_of_Rs(Rs_of_C(Ce)));
    end
end

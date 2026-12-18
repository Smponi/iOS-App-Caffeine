import BeanlineKit
import SwiftUI

struct OnboardingView: View {
    @Binding var isPresented: Bool
    @AppStorage("dailyLimitMg", store: AppGroup.userDefaults) private var dailyLimit: Int = 400
    @AppStorage("hasCompletedOnboarding", store: AppGroup.userDefaults) private var hasCompletedOnboarding: Bool = false
    
    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            
            Image(systemName: "cup.and.saucer.fill")
                .font(.system(size: 60))
                .foregroundColor(.accentColor)
                .padding(.bottom, 20)
            
            Text("onboarding.title")
                .font(.largeTitle)
                .fontWeight(.bold)
                .multilineTextAlignment(.center)
            
            Text("onboarding.description")
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .padding(.horizontal)
            
            Spacer()
            
            VStack {
                Text("onboarding.set_daily_limit")
                    .font(.headline)
                
                HStack {
                    Button {
                        if dailyLimit >= 25 {
                            dailyLimit -= 25
                        }
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .font(.title)
                    }
                    .buttonStyle(.plain)
                    
                    Text("\(dailyLimit) mg")
                        .font(.title2)
                        .fontWeight(.semibold)
                        .frame(minWidth: 120)
                    
                    Button {
                        if dailyLimit <= 950 {
                            dailyLimit += 25
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title)
                    }
                    .buttonStyle(.plain)
                }
                .padding()
                .background(Color(.systemGroupedBackground))
                .cornerRadius(12)
            }
            .padding(.horizontal)
            
            Spacer()
            
            Text("onboarding.disclaimer")
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .padding(.horizontal, 20)
            
            Button {
                hasCompletedOnboarding = true
                isPresented = false
            } label: {
                Text("common.finish")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.accentColor)
                    .foregroundColor(.white)
                    .cornerRadius(12)
            }
            .padding(.horizontal)
            .padding(.bottom, 30)
        }
        .padding()
    }
} 

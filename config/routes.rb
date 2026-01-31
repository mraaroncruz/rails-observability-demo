Rails.application.routes.draw do
  root "dashboard#index"

  resources :repositories, only: [] do
    resources :commits, only: [ :index ]
    post :sync, on: :member
  end

  resources :invoices, only: [ :new, :create, :show ]

  post "sync_all", to: "repositories#sync_all", as: :sync_all

  get "up" => "rails/health#show", as: :rails_health_check
end

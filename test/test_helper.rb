ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require_relative "test_helpers/session_test_helper"

module StubHelper
  def stub_class_method(klass, method_name, result_or_callable = nil)
    replacement = if result_or_callable.respond_to?(:call)
      result_or_callable
    else
      ->(*_args, **_kwargs) { result_or_callable }
    end
    original = klass.method(method_name)
    klass.define_singleton_method(method_name) do |*args, **kwargs|
      replacement.call(*args, **kwargs)
    end
    yield
  ensure
    klass.define_singleton_method(method_name, original)
  end
end

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    include StubHelper
  end
end

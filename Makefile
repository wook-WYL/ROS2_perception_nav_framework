# ============================================================================
# ROS2 Research Framework — Makefile
# ============================================================================
SHELL := /bin/bash
DC := docker compose -f docker/docker-compose.yml
CONTAINER := robot-shell
WS := /workspaces/ros2_framework

.PHONY: help up down shell build clean test logs status image-base image-dev

help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | \
	 awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-20s\033[0m %s\n", $$1, $$2}'

# ---- Docker Lifecycle --------------------------------------------------------
up: ## Start dev container (background)
	$(DC) up -d $(CONTAINER)

down: ## Stop all containers
	$(DC) down

restart: down up ## Restart containers

logs: ## Tail container logs
	$(DC) logs -f $(CONTAINER)

status: ## Show container status
	$(DC) ps

# ---- Development Shell -------------------------------------------------------
shell: ## Enter container bash
	$(DC) exec $(CONTAINER) bash

# ---- Build -------------------------------------------------------------------
build: ## Build all packages (RelWithDebInfo)
	$(DC) exec -u root $(CONTAINER) bash -c "$(WS)/scripts/build_all.sh"

build-clean: ## Clean build (removes build/ install/ log/ then rebuilds)
	$(DC) exec -u root $(CONTAINER) bash -c "rm -rf $(WS)/build $(WS)/install $(WS)/log $(WS)/build_host $(WS)/install_host && $(WS)/scripts/build_all.sh"

build-release: ## Release build
	$(DC) exec -u root $(CONTAINER) bash -c "$(WS)/scripts/build_all.sh --release"

build-debug: ## Debug build
	$(DC) exec $(CONTAINER) bash -c "$(WS)/scripts/build_all.sh --debug"

# ---- Testing -----------------------------------------------------------------
test: ## Run all tests
	$(DC) exec $(CONTAINER) bash -c "cd $(WS) && colcon test --base-paths src && colcon test-result --verbose"

test-pkg: ## Run tests for specific package (usage: make test-pkg PKG=visual_slam)
	$(DC) exec $(CONTAINER) bash -c "cd $(WS) && colcon test --packages-select $(PKG) && colcon test-result --verbose"

# ---- Docker Images -----------------------------------------------------------
image-base: ## Build base Docker image
	docker build -f docker/Dockerfile.base -t ros2_framework:base .

image-dev: ## Build dev Docker image
	docker build -f docker/Dockerfile.dev -t ros2_framework:dev .

# ---- Launch ------------------------------------------------------------------
launch-system: ## Launch full system
	$(DC) exec $(CONTAINER) bash -c "ros2 launch $(WS)/launch/system/system_bringup.launch.py"

launch-perception: ## Launch perception only
	$(DC) exec $(CONTAINER) bash -c "ros2 launch $(WS)/launch/perception/perception_bringup.launch.py"

launch-nav: ## Launch navigation only
	$(DC) exec $(CONTAINER) bash -c "ros2 launch $(WS)/launch/navigation/nav_bringup.launch.py"

launch-sensors: ## Launch camera/sensor drivers only
	$(DC) exec $(CONTAINER) bash -c "ros2 launch $(WS)/launch/drivers/sensors_bringup.launch.py"

# ---- Debug -------------------------------------------------------------------
rviz: ## Launch RViz2
	$(DC) exec -e DISPLAY=$(DISPLAY) $(CONTAINER) bash -c "rviz2 -d $(WS)/config/rviz/default.rviz"

topic-list: ## List all active topics
	$(DC) exec $(CONTAINER) bash -c "ros2 topic list"

topic-info: ## Show info for a topic (usage: make topic-info TOPIC=/odom)
	$(DC) exec $(CONTAINER) bash -c "ros2 topic info $(TOPIC)"

topic-echo: ## Echo a topic (usage: make topic-echo TOPIC=/odom)
	$(DC) exec $(CONTAINER) bash -c "ros2 topic echo $(TOPIC)"

node-list: ## List all nodes
	$(DC) exec $(CONTAINER) bash -c "ros2 node list"

tf-tree: ## Show TF tree
	$(DC) exec $(CONTAINER) bash -c "ros2 run tf2_tools view_frames && cat frames.pdf"

# ---- Data Recording ----------------------------------------------------------
record: ## Record all topics to bag
	$(DC) exec $(CONTAINER) bash -c "ros2 bag record -a -o $(WS)/data/bags/session_$$(date +%Y%m%d_%H%M%S)"

record-topics: ## Record specific topics (usage: make record-topics TOPICS="/odom /scan")
	$(DC) exec $(CONTAINER) bash -c "ros2 bag record $(TOPICS) -o $(WS)/data/bags/session_$$(date +%Y%m%d_%H%M%S)"

play-bag: ## Play a bag file (usage: make play-bag BAG=path/to/bag)
	$(DC) exec $(CONTAINER) bash -c "ros2 bag play $(BAG)"

# ---- Utilities ---------------------------------------------------------------
clean-ws: ## Remove build/install/log
	rm -rf build install log .ccache

reset: down clean-ws ## Full reset
	@echo "Workspace reset complete."

deps-check: ## Check ROS2 package dependencies
	$(DC) exec $(CONTAINER) bash -c "cd $(WS) && rosdep check --from-paths src --ignore-src"

deps-install: ## Install ROS2 package dependencies
	$(DC) exec $(CONTAINER) bash -c "cd $(WS) && rosdep install --from-paths src --ignore-src -r -y"

gpu-info: ## Show GPU status
	$(DC) exec $(CONTAINER) bash -c "nvidia-smi"

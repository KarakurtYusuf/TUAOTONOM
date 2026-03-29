import json
import numpy as np
import cv2
import os
import heapq

def astar(costmap, start, goal):
    h, w = costmap.shape

    def heuristic(a, b):
        return abs(a[0]-b[0]) + abs(a[1]-b[1])

    open_set = []
    heapq.heappush(open_set, (0, start))

    came_from = {}
    g_score = {start: 0}

    while open_set:
        _, current = heapq.heappop(open_set)

        if current == goal:
            path = []
            while current in came_from:
                path.append(current)
                current = came_from[current]
            path.append(start)
            return path[::-1]

        x, y = current

        for dx, dy in [(-1,0),(1,0),(0,-1),(0,1)]:
            nx, ny = x + dx, y + dy

            if 0 <= nx < w and 0 <= ny < h:
                cost = costmap[ny, nx]

                # ENGEL THRESHOLD (kritik)
                if cost > 200:
                    continue

                new_cost = g_score[current] + cost

                if (nx, ny) not in g_score or new_cost < g_score[(nx, ny)]:
                    g_score[(nx, ny)] = new_cost
                    f = new_cost + heuristic((nx, ny), goal)
                    heapq.heappush(open_set, (f, (nx, ny)))
                    came_from[(nx, ny)] = current

    return []

def generate_path():
    base = os.path.dirname(os.path.dirname(__file__))
    input_json = os.path.join(base, "src", "lunar_mission.json")
    output_json = os.path.join(base, "src", "path_plan.json")

    with open(input_json) as f:
        data = json.load(f)

    elevation = np.array(data["elevation"]).astype(np.float32)

    avg = np.mean(elevation)

    # COSTMAP
    costmap = np.abs(elevation - avg)
    costmap = cv2.GaussianBlur(costmap, (9,9), 0)

    # normalize
    costmap = cv2.normalize(costmap, None, 1, 20, cv2.NORM_MINMAX)

    start = (50, 460)
    goal = (460, 50)

    path_pixels = astar(costmap, start, goal)

    print("PATH LEN:", len(path_pixels))

    # FAIL SAFE
    if len(path_pixels) < 5:
        print("⚠️ A* path başarısız → düz path oluşturuluyor")
        path_pixels = [(50+i, 460-i) for i in range(200)]

    path = [{"x": int(x), "y": int(y)} for x, y in path_pixels]

    with open(output_json, "w") as f:
        json.dump({"path": path}, f)

    print("Path hazır")

if __name__ == "__main__":
    generate_path()
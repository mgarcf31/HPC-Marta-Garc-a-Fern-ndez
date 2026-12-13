#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include <cuda.h>

#define N (1 << 20)    // 1,048,576 elementos (según transparencia 119)
#define BLOCK_SIZE 256 // 256 hilos por bloque (según transparencia 119)

#define CUDA_CHECK(call)                                                                               \
    {                                                                                                  \
        cudaError_t err = call;                                                                        \
        if (err != cudaSuccess)                                                                        \
        {                                                                                              \
            fprintf(stderr, "CUDA error en %s:%d: %s\n", __FILE__, __LINE__, cudaGetErrorString(err)); \
            exit(EXIT_FAILURE);                                                                        \
        }                                                                                              \
    }
// KERNEL DE INICIALIZACIÓN EN DEVICE (Versión B de inicialización)
__global__ void initVectorsDevice(float *a, float *b, int n)
{
    int index = blockIdx.x * blockDim.x + threadIdx.x;
    int stride = blockDim.x * gridDim.x;
    for (int i = index; i < n; i += stride)
    {
        a[i] = 1.0f;
        b[i] = 2.0f;
    }
}

// KERNEL ADD - VERSIÓN 1: Cada thread suma un elemento
__global__ void add_1to1(const float *a, const float *b, float *c, int n)
{
    int index = blockIdx.x * blockDim.x + threadIdx.x;
    if (index < n)
    {
        c[index] = a[index] + b[index];
    }
}

// KERNEL ADD - VERSIÓN 2: Usa un stride de blockDim.x * gridDim.x elementos
__global__ void add_stride(const float *a, const float *b, float *c, int n)
{
    int index = blockIdx.x * blockDim.x + threadIdx.x;
    int stride = blockDim.x * gridDim.x;
    for (int i = index; i < n; i += stride)
    {
        c[i] = a[i] + b[i];
    }
}

bool verify(const float *c, int n)
{
    for (int i = 0; i < n; ++i)
    {
        if (fabs(c[i] - 3.0f) > 1e-5)
        {
            printf("Error en indice %d: esperado 3.0, obtenido %f\n", i, c[i]);
            return false;
        }
    }
    return true;
}

int main()
{
    size_t size = N * sizeof(float);
    printf("Suma de vectores de tamano N = %d (%.2f MB por vector) | Block Size = %d\n\n",
           N, size / (1024.0 * 1024.0), BLOCK_SIZE);

    float *h_a = (float *)malloc(size);
    float *h_b = (float *)malloc(size);
    float *h_c = (float *)malloc(size);

    float *d_a, *d_b, *d_c;
    CUDA_CHECK(cudaMalloc((void **)&d_a, size));
    CUDA_CHECK(cudaMalloc((void **)&d_b, size));
    CUDA_CHECK(cudaMalloc((void **)&d_c, size));

    cudaEvent_t start, stop;
    CUDA_CHECK(cudaEventCreate(&start));
    CUDA_CHECK(cudaEventCreate(&stop));
    float ms = 0.0f;

    // Configuraciones de Grid:
    // - Para 1 hilo por elemento: todos los bloques necesarios para cubrir N
    int grid1to1 = (N + BLOCK_SIZE - 1) / BLOCK_SIZE; // 4096 bloques
    // - Para Grid-Stride: grid reducido para reutilizar hilos (ej. 64 bloques)
    int gridStride = 64;
    // CASO 1: Inicializado en HOST + Kernel 1 hilo por elemento
    for (int i = 0; i < N; ++i)
    {
        h_a[i] = 1.0f;
        h_b[i] = 2.0f;
    }
    CUDA_CHECK(cudaMemset(d_c, 0, size));

    CUDA_CHECK(cudaEventRecord(start));
    CUDA_CHECK(cudaMemcpy(d_a, h_a, size, cudaMemcpyHostToDevice));
    CUDA_CHECK(cudaMemcpy(d_b, h_b, size, cudaMemcpyHostToDevice));
    add_1to1<<<grid1to1, BLOCK_SIZE>>>(d_a, d_b, d_c, N);
    CUDA_CHECK(cudaEventRecord(stop));
    CUDA_CHECK(cudaEventSynchronize(stop));
    CUDA_CHECK(cudaGetLastError());
    CUDA_CHECK(cudaEventElapsedTime(&ms, start, stop));

    CUDA_CHECK(cudaMemcpy(h_c, d_c, size, cudaMemcpyDeviceToHost));
    printf("1) Init HOST   + Add 1-a-1    (Grid %4d): %8.4f ms | %s\n",
           grid1to1, ms, verify(h_c, N) ? "OK" : "ERROR");

    // CASO 2: Inicializado en HOST + Kernel con Stride
    for (int i = 0; i < N; ++i)
    {
        h_a[i] = 1.0f;
        h_b[i] = 2.0f;
    }
    CUDA_CHECK(cudaMemset(d_c, 0, size));

    CUDA_CHECK(cudaEventRecord(start));
    CUDA_CHECK(cudaMemcpy(d_a, h_a, size, cudaMemcpyHostToDevice));
    CUDA_CHECK(cudaMemcpy(d_b, h_b, size, cudaMemcpyHostToDevice));
    add_stride<<<gridStride, BLOCK_SIZE>>>(d_a, d_b, d_c, N);
    CUDA_CHECK(cudaEventRecord(stop));
    CUDA_CHECK(cudaEventSynchronize(stop));
    CUDA_CHECK(cudaGetLastError());
    CUDA_CHECK(cudaEventElapsedTime(&ms, start, stop));

    CUDA_CHECK(cudaMemcpy(h_c, d_c, size, cudaMemcpyDeviceToHost));
    printf("2) Init HOST   + Add Stride   (Grid %4d): %8.4f ms | %s\n",
           gridStride, ms, verify(h_c, N) ? "OK" : "ERROR");

    // CASO 3: Inicializado en DEVICE + Kernel 1 hilo por elemento
    CUDA_CHECK(cudaMemset(d_c, 0, size));

    CUDA_CHECK(cudaEventRecord(start));
    initVectorsDevice<<<gridStride, BLOCK_SIZE>>>(d_a, d_b, N);
    add_1to1<<<grid1to1, BLOCK_SIZE>>>(d_a, d_b, d_c, N);
    CUDA_CHECK(cudaEventRecord(stop));
    CUDA_CHECK(cudaEventSynchronize(stop));
    CUDA_CHECK(cudaGetLastError());
    CUDA_CHECK(cudaEventElapsedTime(&ms, start, stop));

    CUDA_CHECK(cudaMemcpy(h_c, d_c, size, cudaMemcpyDeviceToHost));
    printf("3) Init DEVICE + Add 1-a-1    (Grid %4d): %8.4f ms | %s\n",
           grid1to1, ms, verify(h_c, N) ? "OK" : "ERROR");

    // CASO 4: Inicializado en DEVICE + Kernel con Stride
    CUDA_CHECK(cudaMemset(d_c, 0, size));

    CUDA_CHECK(cudaEventRecord(start));
    initVectorsDevice<<<gridStride, BLOCK_SIZE>>>(d_a, d_b, N);
    add_stride<<<gridStride, BLOCK_SIZE>>>(d_a, d_b, d_c, N);
    CUDA_CHECK(cudaEventRecord(stop));
    CUDA_CHECK(cudaEventSynchronize(stop));
    CUDA_CHECK(cudaGetLastError());
    CUDA_CHECK(cudaEventElapsedTime(&ms, start, stop));

    CUDA_CHECK(cudaMemcpy(h_c, d_c, size, cudaMemcpyDeviceToHost));
    printf("4) Init DEVICE + Add Stride   (Grid %4d): %8.4f ms | %s\n",
           gridStride, ms, verify(h_c, N) ? "OK" : "ERROR");

    // Limpieza
    CUDA_CHECK(cudaEventDestroy(start));
    CUDA_CHECK(cudaEventDestroy(stop));
    CUDA_CHECK(cudaFree(d_a));
    CUDA_CHECK(cudaFree(d_b));
    CUDA_CHECK(cudaFree(d_c));
    free(h_a);
    free(h_b);
    free(h_c);

    return 0;
}
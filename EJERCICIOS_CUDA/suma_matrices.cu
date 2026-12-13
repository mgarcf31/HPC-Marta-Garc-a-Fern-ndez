#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include <cuda.h>

#define CUDA_CHECK(call)                                                                               \
    {                                                                                                  \
        cudaError_t err = call;                                                                        \
        if (err != cudaSuccess)                                                                        \
        {                                                                                              \
            fprintf(stderr, "CUDA error en %s:%d: %s\n", __FILE__, __LINE__, cudaGetErrorString(err)); \
            exit(EXIT_FAILURE);                                                                        \
        }                                                                                              \
    }

// VERSIÓN 1: Un hilo por cada elemento de la matriz (Grid 2D)
__global__ void matrixAdd_1to1(const float *A, const float *B, float *C, int N)
{
    int col = blockIdx.x * blockDim.x + threadIdx.x;
    int row = blockIdx.y * blockDim.y + threadIdx.y;

    if (row < N && col < N)
    {
        int idx = row * N + col;
        C[idx] = A[idx] + B[idx];
    }
}

// VERSIÓN 2: Cada hilo suma un conjunto de elementos consecutivos (Chunks)
__global__ void matrixAdd_consecutive(const float *A, const float *B, float *C, long long totalElements)
{
    long long tid = (long long)blockIdx.x * blockDim.x + threadIdx.x;
    long long totalThreads = (long long)gridDim.x * blockDim.x;

    // Número de elementos consecutivos que procesa cada hilo
    long long chunkSize = (totalElements + totalThreads - 1) / totalThreads;
    long long start = tid * chunkSize;
    long long end = start + chunkSize;
    if (end > totalElements)
        end = totalElements;

    for (long long i = start; i < end; ++i)
    {
        C[i] = A[i] + B[i];
    }
}

// VERSIÓN 3: Cada hilo suma un conjunto de elementos usando stride
__global__ void matrixAdd_stride(const float *A, const float *B, float *C, long long totalElements)
{
    long long tid = (long long)blockIdx.x * blockDim.x + threadIdx.x;
    long long stride = (long long)gridDim.x * blockDim.x;

    for (long long i = tid; i < totalElements; i += stride)
    {
        C[i] = A[i] + B[i];
    }
}

// Función auxiliar para verificar que C[i] == A[i] + B[i]
bool verifyResult(const float *A, const float *B, const float *C, long long totalElements)
{
    for (long long i = 0; i < totalElements; ++i)
    {
        if (fabs(C[i] - (A[i] + B[i])) > 1e-5)
        {
            printf("Error en indice %lld: esperado %f, obtenido %f\n", i, A[i] + B[i], C[i]);
            return false;
        }
    }
    return true;
}

int main(int argc, char **argv)
{
    int N = 4096; // Tamaño por defecto: 4096 x 4096
    if (argc > 1)
    {
        N = atoi(argv[1]);
    }

    long long totalElements = (long long)N * N;
    size_t size = totalElements * sizeof(float);

    printf("Suma de matrices de tamaño %d x %d (%lld elementos, %.2f MB por matriz)\n",
           N, N, totalElements, size / (1024.0 * 1024.0));

    // Reserva e inicialización en Host
    float *h_A = (float *)malloc(size);
    float *h_B = (float *)malloc(size);
    float *h_C = (float *)malloc(size);

    for (long long i = 0; i < totalElements; ++i)
    {
        h_A[i] = 1.0f;
        h_B[i] = 2.0f;
    }

    // Reserva en Device
    float *d_A, *d_B, *d_C;
    CUDA_CHECK(cudaMalloc((void **)&d_A, size));
    CUDA_CHECK(cudaMalloc((void **)&d_B, size));
    CUDA_CHECK(cudaMalloc((void **)&d_C, size));

    CUDA_CHECK(cudaMemcpy(d_A, h_A, size, cudaMemcpyHostToDevice));
    CUDA_CHECK(cudaMemcpy(d_B, h_B, size, cudaMemcpyHostToDevice));

    cudaEvent_t start, stop;
    CUDA_CHECK(cudaEventCreate(&start));
    CUDA_CHECK(cudaEventCreate(&stop));
    float ms1 = 0, ms2 = 0, ms3 = 0;

    // EJECUCIÓN VERSIÓN 1: 1 hilo por elemento (Grid 2D de bloques 16x16)
    dim3 block2D(16, 16);
    dim3 grid2D((N + block2D.x - 1) / block2D.x, (N + block2D.y - 1) / block2D.y);

    CUDA_CHECK(cudaMemset(d_C, 0, size));
    CUDA_CHECK(cudaEventRecord(start));
    matrixAdd_1to1<<<grid2D, block2D>>>(d_A, d_B, d_C, N);
    CUDA_CHECK(cudaEventRecord(stop));
    CUDA_CHECK(cudaEventSynchronize(stop));
    CUDA_CHECK(cudaGetLastError());
    CUDA_CHECK(cudaEventElapsedTime(&ms1, start, stop));

    CUDA_CHECK(cudaMemcpy(h_C, d_C, size, cudaMemcpyDeviceToHost));
    printf("1) Un hilo por elemento   : %8.4f ms | Verificacion: %s\n",
           ms1, verifyResult(h_A, h_B, h_C, totalElements) ? "OK" : "ERROR");

    // CONFIGURACIÓN PARA VERSIONES 2 Y 3 (Grid reducido: 128 bloques x 256 hilos)
    int threadsPerBlock = 256;
    int numBlocks = 128; // 32,768 hilos en total -> cada hilo procesa ~512 elementos

    // EJECUCIÓN VERSIÓN 2: Elementos consecutivos por hilo
    CUDA_CHECK(cudaMemset(d_C, 0, size));
    CUDA_CHECK(cudaEventRecord(start));
    matrixAdd_consecutive<<<numBlocks, threadsPerBlock>>>(d_A, d_B, d_C, totalElements);
    CUDA_CHECK(cudaEventRecord(stop));
    CUDA_CHECK(cudaEventSynchronize(stop));
    CUDA_CHECK(cudaGetLastError());
    CUDA_CHECK(cudaEventElapsedTime(&ms2, start, stop));

    CUDA_CHECK(cudaMemcpy(h_C, d_C, size, cudaMemcpyDeviceToHost));
    printf("2) Elementos consecutivos : %8.4f ms | Verificacion: %s\n",
           ms2, verifyResult(h_A, h_B, h_C, totalElements) ? "OK" : "ERROR");

    // EJECUCIÓN VERSIÓN 3: Elementos con stride (Grid-Stride Loop)
    CUDA_CHECK(cudaMemset(d_C, 0, size));
    CUDA_CHECK(cudaEventRecord(start));
    matrixAdd_stride<<<numBlocks, threadsPerBlock>>>(d_A, d_B, d_C, totalElements);
    CUDA_CHECK(cudaEventRecord(stop));
    CUDA_CHECK(cudaEventSynchronize(stop));
    CUDA_CHECK(cudaGetLastError());
    CUDA_CHECK(cudaEventElapsedTime(&ms3, start, stop));

    CUDA_CHECK(cudaMemcpy(h_C, d_C, size, cudaMemcpyDeviceToHost));
    printf("3) Elementos con stride   : %8.4f ms | Verificacion: %s\n",
           ms3, verifyResult(h_A, h_B, h_C, totalElements) ? "OK" : "ERROR");

    // Liberación de recursos
    CUDA_CHECK(cudaEventDestroy(start));
    CUDA_CHECK(cudaEventDestroy(stop));
    CUDA_CHECK(cudaFree(d_A));
    CUDA_CHECK(cudaFree(d_B));
    CUDA_CHECK(cudaFree(d_C));
    free(h_A);
    free(h_B);
    free(h_C);

    return 0;
}
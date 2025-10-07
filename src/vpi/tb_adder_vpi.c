/*
 * tb_adder_vpi.c: Um testbench VPI completo para o módulo 'adder'.
 * Versão 2: Corrige o crash passando o handle do escopo para o callback.
 */
#include <vpi_user.h>
#include "re.h"

// Protótipos de função
static int run_adder_checker(char *user_data);
static int check_adder_result(p_cb_data cb_data);
static void teste_regex();
void register_adder_vpi_tasks();

// Função principal do teste, chamada pelo Verilog via $run_adder_checker
static int run_adder_checker(char *user_data) {
    vpi_printf("  [VPI] Testbench em C iniciado.\n");

    // --- Obter handles para os sinais do DUT ---
    vpiHandle scope_handle, handle_a, handle_b, handle_cin;

    // Obter o handle para o escopo atual (o módulo onde a task foi chamada)
    scope_handle = vpi_handle(vpiScope, NULL);
    handle_a = vpi_handle_by_name("a_reg", scope_handle);
    handle_b = vpi_handle_by_name("b_reg", scope_handle);
    handle_cin = vpi_handle_by_name("cin_reg", scope_handle);

    if (!handle_a || !handle_b || !handle_cin) {
        vpi_printf("  [VPI][ERRO] Nao foi possivel encontrar os handles de entrada!\n");
        vpi_control(vpiFinish, 1);
        return 1;
    }

    // --- Aplicar os valores de entrada ---
    s_vpi_value current_val;
    current_val.format = vpiIntVal;

    vpi_printf("  [VPI] Aplicando entradas: a=5, b=10, cin=1\n");
    current_val.value.integer = 5;
    vpi_put_value(handle_a, &current_val, NULL, vpiNoDelay);

    current_val.value.integer = 10;
    vpi_put_value(handle_b, &current_val, NULL, vpiNoDelay);

    current_val.value.integer = 1;
    vpi_put_value(handle_cin, &current_val, NULL, vpiNoDelay);

    // --- Agendar a verificação do resultado ---
    s_vpi_time my_time;
    my_time.type = vpiSimTime;
    my_time.high = 0;
    my_time.low = 10; // Agendar para daqui a 10 unidades de tempo

    s_cb_data cb_data_s;
    cb_data_s.reason    = cbAfterDelay; // Tipo de callback: após um delay
    cb_data_s.cb_rtn    = check_adder_result; // Função a ser chamada
    cb_data_s.obj       = NULL;
    cb_data_s.time      = &my_time;
    cb_data_s.value     = NULL;
    // Passa o handle do escopo para o callback, para que ele saiba onde está.
    cb_data_s.user_data = (char*)scope_handle;
    vpi_register_cb(&cb_data_s);

    return 0;
}

// Esta função é chamada pelo simulador após o delay de 10 unidades de tempo
static int check_adder_result(p_cb_data cb_data) {
    vpi_printf("  [VPI] Verificando o resultado...\n");

    // --- Obter handles para os sinais de SAÍDA ---
    vpiHandle scope_handle, handle_sum, handle_cout;

    // Recupera o handle do escopo que foi passado como user_data
    scope_handle = (vpiHandle)cb_data->user_data;
    handle_sum = vpi_handle_by_name("sum_wire", scope_handle);
    handle_cout = vpi_handle_by_name("cout_wire", scope_handle);

    if (!handle_sum || !handle_cout) {
        vpi_printf("  [VPI][ERRO] Nao foi possivel encontrar os handles de saida!\n");
        vpi_control(vpiFinish, 1);
        return 1;
    }

    // --- Ler os valores de saída ---
    s_vpi_value current_val;
    current_val.format = vpiIntVal;

    vpi_get_value(handle_sum, &current_val);
    int sum_val = current_val.value.integer;

    vpi_get_value(handle_cout, &current_val);
    int cout_val = current_val.value.integer;

    // --- Verificar o resultado ---
    int expected_sum = 5 + 10 + 1;
    int actual_sum = (cout_val << 4) | sum_val;

    if (actual_sum == expected_sum) {
        vpi_printf("  [VPI] SUCESSO! Resultado: %d. Esperado: %d\n", actual_sum, expected_sum);
        vpi_control(vpiFinish, 0); // Termina a simulação com sucesso
    } else {
        vpi_printf("  [VPI] FALHA! Resultado: %d. Esperado: %d\n", actual_sum, expected_sum);
        vpi_control(vpiFinish, 1); // Termina a simulação com falha
    }

    return 0;
}

static void teste_regex() {

    vpi_printf("\n--- Tiny-Regex-C Example ---\n");
    const char* pattern = "\\d+"; // Pattern for one or more digits (\\d becomes \d in the string)
    const char* text_to_search = "The year is 2024.";
    int match_idx;
    int match_length;
    
    vpi_printf("Searching for pattern '%s' in text '%s'\n", pattern, text_to_search);
    match_idx = re_match(pattern, text_to_search, &match_length);

    if (match_idx != -1) {
        vpi_printf("  -> Match found at index: %d with length %d\n", match_idx, match_length);
    } else {
        vpi_printf("  -> No match found.\n");
    }
    vpi_printf("--- End of Example ---\n");
}

// Função de registro, similar ao exemplo hello_world
void register_adder_vpi_tasks() {

    teste_regex();

    s_vpi_systf_data tf_data;
    tf_data.type      = vpiSysTask;
    tf_data.tfname    = "$adder_checker";
    tf_data.calltf    = run_adder_checker;
    tf_data.compiletf = 0;
    tf_data.sizetf    = 0;
    tf_data.user_data = 0;
    vpi_register_systf(&tf_data);
}

// Array de inicialização que o Icarus procura
void (*vlog_startup_routines[])() = {
    register_adder_vpi_tasks,
    0
};
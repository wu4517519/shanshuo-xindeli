%% ---------------------------------------
%% code工具函数
%% @author cayleung@gmail.com
%% @end
%% ---------------------------------------
-module(code_util).
-export([
        eval/1     %% 解析运行一个字符串
        ,test/1     %% 进行比较操作
    ]
).
-include("common.hrl").


%% @spec eval(CodeStrOrBin) -> Value
%% @doc 执行一个字符串
eval(Bin) when is_binary(Bin) ->
    eval(binary_to_list(Bin));
eval(Str) when is_list(Str) ->
    {ok, Ts, _} = erl_scan:string(Str),
    Ts1 = case eval_f1(Ts) of
        [{dot, _} | _] -> Ts;
        TsR -> eval_f1([{dot, 1} | TsR])
    end,
    {ok, Expr} = erl_parse:parse_exprs(Ts1),
    {value, Value, _} = erl_eval:exprs(Expr, []),
    Value.

eval_f1([] = L) -> L;
eval_f1([_] = L) -> L;
eval_f1([A, B]) -> [B, A];
eval_f1([A, B | L]) -> lists:reverse(L, [B, A]).

%% @spec test({Symbol, V1, V2}) -> Bool
test({'>', V1, V2}) -> V1 > V2;
test({'<', V1, V2}) -> V1 < V2;
test({'>=', V1, V2}) -> V1 >= V2;
test({'=<', V1, V2}) -> V1 =< V2;
test({'==', V1, V2}) -> V1 == V2;
test({'/=', V1, V2}) -> V1 /= V2;
test({'in', V1, V2}) -> lists:member(V1, V2);
test({'not', V1}) -> not V1;
test(Other) -> 
    ?ERR("~w", [Other]),
    false.

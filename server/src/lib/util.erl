%%----------------------------------------------------
%% @doc 工具包
%% @author cayleung@gmail.com
%% @end
%%----------------------------------------------------
-module(util).
-export([
    sleep/1
    ,is_process_alive/1
    ,get/2
    ,exec_fun/3

      %% 定时器类
    , set_ms_timer/3, set_ms_timer/4
    , set_timer/3, set_timer/4, get_timer/1
    , unset_timer/1, unset_timers/1, unset_all_timer/0
    , has_timer/1

      %% 数字类
    , floor/1, ceil/1, round/1
    , ufloor/1, uceil/1, uround/1
    , rand/2, rand_per_mille/1
    , uint/1, uint/2, uint32/1, uint16/1, uint_i/1
    , int_bool/1, pow/2, abs/1

      %% 格式转换类
    , format/2, format_ex/2, ip_to_binary/1
    , term_to_binary/1, term_to_base_binary/1, binary_to_term/1

      %% ets类
    , ets_lookup_element/3, ets_lookup_element/4
    , ets_update_element/3


      %% 特殊类 ------------------------------------------
    , if_in_list/3, if_val/3
    , if_undefined/2, if_true/3, if_true_run/2, if_true_run/3, if_true_int/3

      %% ,get_tuplelist_value/3, set_tuplelist_value/4           %% tuple中tuplelist属性操作
    , apply_begin/1, apply/4, apply_commit/1, apply_clean/1, apply_clean_all/1 %% 调用事务
      %% 分页
    , pages/3
      %% 转百分比
    , to_percentage/1
      %% 其它
    , term_to_string/1
    , string_to_term/1
    , term_to_bitstring/1
    , for/3
    , check_range/3
    , permillage_correct/2
    , is_same_pos/2
    , to_atom/1
    , get_stacktrace/0
    , print_stacktrace/0
    , rand_table/1
    , rand_list/1
    , rand_list/2
    , rand_list_n/2
    , rand_list_n/3
    , load/1
    , save/2
    , template/2
    , template_replace/2
    , md5/1
    , cn/1
    , cn/2
    , fbin/2
    , flist/1
    , flist/2
    , keys_sort/2
    , to_list/1
    , to_binary/1
    , close_dets/1
    %% tools工具使用
    ,multi_exec/3
    ,multi_exec/4
    ,sync_multi_exec/3
    ,sync_multi_exec/4
    ,shuffle/1
    ,fun_form_mod/1
]).

-export([atom_to_int/1, int_to_atom/1]).

-include("common.hrl").

%-define(uint32, 4294967295).
%-define(uint16, 65535).
%-define(uint8,  255).

-include_lib("kernel/include/file.hrl").

%% @spec is_process_alive(P) -> true | false
%% P = pid()
%% @doc 检查进程是否存活(可检查远程节点上的进程)
is_process_alive(P) when is_pid(P) ->
    case node() =:= node(P) of
        true ->
            erlang:is_process_alive(P);
        false ->
            case catch big_world_lib:call({pid, P}, erlang, is_process_alive, [P]) of
                true -> true;
                false -> false;
                _ -> false
            end
    end;
is_process_alive(_) ->
    false.

%% 获取进程字典
get(Key, DefVal) ->
    case get(Key) of
        undefined -> DefVal;
        Val -> Val
    end.

%% @doc 执行方法
exec_fun(undefined, Fun, Args) -> erlang:apply(Fun, Args);
exec_fun(Mon, Fun, Args) -> erlang:apply(Mon, Fun, Args).

%% @doc 程序暂停执行时长(单位:毫秒)
-spec sleep(T::integer()) -> ok.
sleep(T) ->
    receive
    after
        T -> ok
    end.

%% @spec set_ms_timer(Name, MS, Info) -> void()
%% Name = atom() | list()
%% MS = int()
%% Info = term()
%% @doc 设置用进程字典存放的定时器  set_ms_timer(Name, MS, self(), Info)
set_ms_timer(Name, MS, Info) -> set_ms_timer(Name, MS, self(), Info).
%% @spec set_ms_timer(Name, MS, Pid, Info) -> void()
%% Name = atom() | list()
%% MS = int()
%% Pid = pid()
%% Info = term()
%% @doc 设置用进程字典存放的定时器
set_ms_timer({check_timer, Name}, MS, Pid, Info) ->
    case has_timer(Name) of
        false -> set_ms_timer(Name, MS, Pid, Info);
        _ -> false
    end;
set_ms_timer(Name, MS, Pid, Info) when is_integer(MS) ->
    case get('$dict_timer') of
        undefined ->
            put('$dict_timer',
                gb_trees:enter(Name, erlang:send_after(MS, Pid, Info), gb_trees:empty())
            );
        Tree ->
            case gb_trees:lookup(Name, Tree) of
                none ->
                    put('$dict_timer', gb_trees:enter(Name, erlang:send_after(MS, Pid, Info), Tree));
                {value, Ref} ->
                    erlang:cancel_timer(Ref),
                    put('$dict_timer',
                        gb_trees:enter(Name, erlang:send_after(MS, Pid, Info), gb_trees:delete(Name, Tree))
                    )
            end
    end.

%% @spec set_timer(Name, TimeMix, Info) -> void()
%% Name = atom() | list()
%% TimeMix = time() | Sec
%% Sec = int()
%% Info = term()
%% @doc 设置用进程字典存放的定时器
set_timer(Name, TimeMix, Info) -> set_timer(Name, TimeMix, self(), Info).
%% @spec set_timer(Name, TimeMix, Pid, Info) -> void()
%% Name = atom() | list()
%% TimeMix = time() | Sec
%% Sec = int()
%% Pid = pid()
%% Info = term()
%% @doc 设置用进程字典存放的定时器
set_timer(Name, {H, M, S}, Pid, Info) ->
    Sec = date:next_diff({H, M, S}),
    set_timer(Name, Sec, Pid, Info);
set_timer(Name, Sec, Pid, Info) when is_integer(Sec) ->
    NewSec = case Sec >= 0 of
                 true -> Sec;
                 _ ->
                     ?ERR("设置用进程字典存放的定时器错误[Name:~w][Sec:~w][Info:~w], stack:~w",
                          [Name, Sec, Info, util:get_stacktrace()]),
                     1
             end,
    set_ms_timer(Name, NewSec * 1000, Pid, Info).

%% @spec get_timer(Name) -> int() | false
%% Name = atom() | list()
%% @doc 获取用进程字典存放的定时器
get_timer(Name) ->
    case get('$dict_timer') of
        undefined -> false;
        Tree ->
            case gb_trees:lookup(Name, Tree) of
                none -> false;
                {value, Ref} ->
                    erlang:read_timer(Ref)
            end
    end.

%% 判断是否存在指定定时器
-spec has_timer(any()) -> true | false.
has_timer(Name) ->
    case get('$dict_timer') of
        undefined -> false;
        Tree ->
            case gb_trees:lookup(Name, Tree) of
                none -> false;
                {value, _Ref} -> true 
            end 
    end.

%% @spec unset_timer(Name) -> void()
%% @doc 清除用进程字典存放的Name定时器，清除set_timer/3,set_timer/4,set_ms_timer/3,set_ms_timer/4设置的定时器
unset_timer(Name) ->
    case get('$dict_timer') of
        undefined -> ok;
        Tree ->
            case gb_trees:lookup(Name, Tree) of
                none -> ok;
                {value, Ref} ->
                    erlang:cancel_timer(Ref),
                    put('$dict_timer', gb_trees:delete(Name, Tree))
            end
    end.

%% @spec unset_timers(Names) -> void()
%% Names = [term()]
%% @doc 清除多个定时器
unset_timers(Names) ->
    case get('$dict_timer') of
        undefined -> ok;
        Tree ->
            unset_timers_f1(Names, Tree),
            ok
    end.
unset_timers_f1([], Tree) -> put('$dict_timer', Tree);
unset_timers_f1([Name | T], Tree) ->
    case gb_trees:lookup(Name, Tree) of
        none -> unset_timers_f1(T, Tree);
        {value, Ref} ->
            erlang:cancel_timer(Ref),
            unset_timers_f1(T, gb_trees:delete(Name, Tree))
    end.


%% @spec unset_all_timer() -> void()
%% @doc 清除用进程字典存放的所有定时器
unset_all_timer() ->
    case erase('$dict_timer') of
        undefined -> ok;
        Tree -> gb_trees:map(fun(_K, Ref) -> erlang:cancel_timer(Ref) end, Tree)
    end.

%% @spec ceil(Float) -> int()
%% Float = float()
%% @doc 取大于Float的最小整数
ceil(Float) ->
    T = erlang:trunc(Float),
    case Float > T of
        true -> T + 1;
        _ -> T
    end.
%% @spec uceil(Float) -> int()
%% Float = float()
%% @doc 取大于Float的最小自然数（最小的大于等于0的整数
uceil(Float) when Float > 0 ->
    ceil(Float);
uceil(_) ->
    0.

%% @spec floor(Float) -> int()
%% Float = float()
%% @doc  取小于Float的最大整数
floor(Float) ->
    T = erlang:trunc(Float),
    case T > Float of 
        true -> T - 1;
        _ -> T 
    end.

%% @spec ufloor(Float) -> int()
%% Float = float()
%% @doc  取小于Float的最大自然数（最大的大于等于0的整数
ufloor(Float) when Float > 0 ->
    erlang:trunc(Float);
ufloor(_Float) ->
    0.

%% @spec round(Float) -> int()
%% Float = float()
%% @doc  Float四舍五入
round(Float) ->
    erlang:round(Float).

%% @spec uround(Float) -> int()
%% Float = float()
%% @doc  Float四舍五入（返回一个自然数即大于等于0的整数
uround(Float) when Float > 0 ->
    erlang:round(Float);
uround(_) ->
    0.

%% @spec abs(Float) -> int()
%% Float = float()
%% @doc  Float取绝对值
abs(Float) when Float >= 0 ->
    Float;
abs(Float) ->
    -Float.

%% @spec rand(Min, Max) -> int()
%% Min = int()
%% Max = int()
%% @doc 产生一个介于Min到Max之间的随机整数（依赖于sys_rand进程
rand(Min, Max) when Min >= Max -> Min;
rand(Min, Max) ->
    %% 如果没有种子，将从核心服务器中去获取一个种子，以保证不同进程都可取得不同的种子
    %% @todo 这个机制有必要改进下
    case get(rand_seed) of
        undefined ->
            case crypto:strong_rand_bytes(12) of
                <<A:32,B:32,C:32>> -> 
                    rand:seed(exsplus, {A,B,C}),
                    ok;
                    %%put(rand_seed, {A,B,C});
                _ ->
                    ignore
            end;
        _ ->
            ignore
    end,
    M = Min - 1,
    rand:uniform(Max - M) + M.
    %% M = (Max - Min + 1),
    %% rand:uniform(M * 10) rem M + Min.

%% @spec rand_per_mille(R) -> bool()
%% @doc 随机千分率判断是否命中
rand_per_mille(R) when R >= 1000 -> true;
rand_per_mille(R) ->
    rand(1, 10000) =< R * 10.

%% @spec rand_table([{Weight, Data} |_]) -> Data | undefined
%% @doc 按权重随机选出Data
rand_table([])->undefined;
rand_table([{_Weight, _Data} | _] = Table)->
    Max = lists:sum([Weight || {Weight, _} <- Table]),
    Rand = rand(1, Max),
    rand_table1(0, Rand, Table).

rand_table1(_SubSum, _Rand, [])->undefined;
rand_table1(SubSum, Rand, [{Weight, Data} | T])->
    case Rand > SubSum andalso Rand =< SubSum + Weight of
        true ->
            Data;
        _ ->
            rand_table1(SubSum + Weight, Rand, T)
    end.

%% @doc 从一个list中随机取出一项
-spec rand_list(List::list()) -> undefined | term().
rand_list([]) -> undefined;
rand_list([I]) -> I;
rand_list(List) ->
    Idx = rand(1, length(List)),
    get_term_from_list(List, Idx).
get_term_from_list([H | _T], 1) ->
    H;
get_term_from_list([_H | T], Idx) ->
    get_term_from_list(T, Idx - 1).

%% @doc 从一个list中按各项权重值随机取出一项 每项为tuple()
-spec rand_list(List::[tuple()], Pos::pos_integer()) -> undefined | tuple().
rand_list([], _Pos) -> undefined;
rand_list([I], _Pos) -> I;
rand_list(List0, Pos) ->
    List = shuffle(List0),
    Sum = lists:sum([element(Pos, I) || I <- List]),
    RandVal = rand(1, Sum),
    get_rand_tuple(List, Pos, RandVal).
get_rand_tuple([H | T], Pos, RandVal) ->
    Rand = element(Pos, H),
    case RandVal =< Rand of
        true -> H;
        false -> get_rand_tuple(T, Pos, RandVal - Rand)
    end.

%% 随机从列表取n项
rand_list_n([], _) -> undefined;
rand_list_n([I], 1) -> [I];
rand_list_n(List, Num) ->
    do_rand_list_n_3(List, Num, []).
do_rand_list_n_3([], _, GetList) -> GetList;
do_rand_list_n_3(_, Num, GetList) when Num =< 0 -> GetList;
do_rand_list_n_3(List, Num, GetList) ->
    Idx = rand(1, length(List)),
    {Get, NewList} = get_term_from_list(List, Idx, []),
    do_rand_list_n_3(NewList, Num - 1, [Get | GetList]).
get_term_from_list([H | T], 1, List) -> {H, List ++ T};
get_term_from_list([H | T], Idx, List) -> get_term_from_list(T, Idx - 1, [H | List]).

%% @doc 从一个list根据权重取出n项
rand_list_n([], _Pos, _Num) -> [];
rand_list_n([I], _Pos, 1) -> [I];
rand_list_n(List, Pos, Num) when is_integer(Pos) ->
    Sum = lists:sum([element(Pos, I) || I <- List]),
    rand_list_n(List, Pos, Sum, Num, []);
rand_list_n(List, Pos, Num) ->
    Sum = lists:sum([maps:get(Pos, I) || I <- List]),
    rand_list_n(List, Pos, Sum, Num, []).

rand_list_n(_List, _Pos, _Sum, Num, GetList) when Num =< 0 -> GetList;
rand_list_n([], _, _, _, GetList) -> GetList;
rand_list_n(List, Pos, Sum, Num, GetList) ->
    Seed = util:rand(1, Sum),
    case do_rand_list_n(List, Pos, Seed, Sum) of
        {NewList, Get, NewSum} ->
            rand_list_n(NewList, Pos, NewSum, Num - 1, [Get | GetList]);
        {false, Reason} ->
            ?ERR("随机数据发生错误，数据内容为:~w", [Reason]),
            rand_list_n(List, Pos, Sum, Num - 1, GetList)
    end.
do_rand_list_n(List, Pos, Seed, Sum) ->
    do_rand_list_n(List, Pos, Seed, Sum, 0, []).
do_rand_list_n([], _Pos, _Seed, _Sum, _Range, _Back)  -> {false, util:flist("~w",[_Back])};
do_rand_list_n([L | T], Pos, Seed, Sum, Range, Back) when is_integer(Pos) ->
    Ratio = element(Pos, L),
    case Seed =< (Ratio + Range) of
        true -> {T ++ Back, L, Sum - Ratio};
        false ->
            do_rand_list_n(T, Pos, Seed, Sum, Range + Ratio, [L | Back])
    end;
do_rand_list_n([L | T], Pos, Seed, Sum, Range, Back) ->
    Ratio = maps:get(Pos, L),
    case Seed =< (Ratio + Range) of
        true -> {T ++ Back, L, Sum - Ratio};
        false ->
            do_rand_list_n(T, Pos, Seed, Sum, Range + Ratio, [L | Back])
    end.

%% @spec pow(X, Y) -> Int
%% X, Y, Int = uint()
%% @doc 返回 X 的 Y 次方
%% uint(-1) -> 0.
pow(X, Y) ->
    uint(math:pow(X, Y)).

%% @spec uint(Int) -> Uint
%% Int = int()
%% Uint = uint()
%% @doc 将有符号整型转成无符号整型，注意跟abs的区别
%% uint(-1) -> 0.
uint(Int) when Int > 0 -> trunc(Int);
uint(_) -> 0.

uint_i(Int) when Int > 0 -> Int;
uint_i(_) -> 0.

%% @spec uint(Val, UpperLimit) -> uint()
%%
%% @doc 获取限制范围在UpperLimit内的正整数
uint(Val, UpperLimit) ->
    min(uint(Val), UpperLimit).

%% @spec uint32(Int) -> Uint
%% Int = int()
%% Uint = uint32()
%% @doc 将有符号整型转成无符号整型32，注意跟abs的区别
%% uint32(-1) -> 0.
uint32(Int) when Int > ?uint32 -> ?uint32;
uint32(Int) -> uint(Int).

%% @spec uint16(Int) -> Uint
%% Int = int()
%% Uint = uint16()
%% @doc 将有符号整型转成无符号整型32，注意跟abs的区别
%% uint16(-1) -> 0.
uint16(Int) when Int > ?uint16 -> ?uint16;
uint16(Int) -> uint(Int).


%% @spec int_bool(Val) -> int_bool()
%% @doc 强制转化为int_bool()
int_bool(?true) -> ?true;
int_bool(true) -> ?true;
int_bool(_) -> ?false.

%% @spec format(Format, Args) -> binary()
%% Format = iolist() | list() | binary()
%% Args = [term()]
%% @doc 格式化为binary，转换过的中文才能正常显示（用于提示信息合并
format(Format, Args) ->
    unicode:characters_to_binary(io_lib:format(Format, Args)).

%% @spec format(Format, Args) -> binary()
%% Format = list() | binary()
%% Args = [int()|string()|binary()]
%% @doc 格式化为binary，转换过的中文才能正常显示（用于提示信息合并
format_ex(Format, Args) when is_binary(Format) ->
    format_ex(binary_to_list(Format), Args, []);
format_ex(Format, Args) when is_list(Format) ->
    format_ex(Format, Args, []).

format_ex([], _Args, Res) -> list_to_binary(lists:reverse(Res));
format_ex([$~, $w | T], [A | Args], Res) when is_integer(A) ->
    format_ex(T, Args, [integer_to_list(A) | Res]);
format_ex([$~, $w | T], [A | Args], Res) when is_atom(A) ->
    format_ex(T, Args, [atom_to_list(A) | Res]);
format_ex([$~, $s | T], [A | Args], Res) ->
    format_ex(T, Args, [A | Res]);
format_ex([C | T], Args, Res) ->
    format_ex(T, Args, [C | Res]).

%% @spec ip_to_binary(Ip) -> binary()
%% Ip = ip()
%% @doc  ip()转binary
ip_to_binary({P1, P2, P3, P4}) ->
    list_to_binary([integer_to_list(P1) ++ "." ++ integer_to_list(P2) ++ "." ++ integer_to_list(P3) ++ "." ++ integer_to_list(P4)]).

%% @spec term_to_binary(Term) -> binary()
%% Term = term()
%% @doc  数据结构序列化为可视binary（字符串不会被分解，可以用binary_to_term还原
term_to_binary(Term) ->
    list_to_binary(io_lib:format("~p", [Term])).

%% @spec term_to_base_binary(Term) -> binary()
%% Term = term()
%% @doc  数据结构序列化为可视binary（所有字符串会被分解为[int()]，可以用binary_to_term还原
term_to_base_binary(Term) ->
    list_to_binary(io_lib:format("~w", [Term])).

%% @spec binary_to_term(Bin) -> term()
%% Bin = binary()
%% @doc  binary反序列化为term()
binary_to_term(Bin) ->
    Bin2 = re:replace(Bin, "<\\d+\\.\\d+\\.\\d+>", "0", [{return, binary}]),
    case erlang:size(Bin) =:= erlang:size(Bin2) of
        true -> ignore;
        false -> ?ERR("骚年，你的这货~s,里面有存pid。干掉它吧！", [Bin])
    end,
    case erl_scan:string(binary_to_list(Bin2) ++ ".") of
        {ok, Tokens, _} ->
            case erl_parse:parse_term(Tokens) of
                {ok, Term} -> Term;
                _Err -> undefined
            end;
        _Error -> undefined
    end.

%% @spec ets_lookup_element(Tab, Key, Pos) -> null | term()
%% Tab = int() | atom()
%% Key = atom()
%% Pos = int()
%% Def = term()
%% @doc ets:lookup_element返回Val值，相当于ets_lookup_element(Tab, Key, Pos, null).
ets_lookup_element(Tab, Key, Pos) ->
    ets_lookup_element(Tab, Key, Pos, null).
%% @spec ets_lookup_element(Tab, Key, Pos, Def) -> Def | term()
%% Tab = int() | atom()
%% Key = atom()
%% Pos = int()
%% Def = term()
%% @doc ets:lookup_element返回Val值，其实就是 ets:lookup_element/3做了catch处理
ets_lookup_element(Tab, Key, Pos, Def) ->
    case catch ets:lookup_element(Tab, Key, Pos) of
        {'EXIT', _} -> Def;
        Elem -> Elem
    end.

%% @spec ets_update_element(Tab, Key, Mix) -> void()
%% Tab = int() | atom()
%% Key = atom()
%% Mix = {Pos, Value} | [{Pos, Value}]
%% @doc ets:update_element做了catch处理
%% <div>当然这里要自己确定参数是否合法，加catch是为了捕捉找不到时的报错</div>
ets_update_element(Tab, Key, Mix) ->
    catch ets:update_element(Tab, Key, Mix).

%% 特殊类 --------------------------------------------
%% @spec if_in_list(Val, List, DefVal) -> NewVal
%%
%% @doc 值不在列表中则给一个默认值
if_in_list(Val, List, DefVal) ->
    case lists:member(Val, List) of
        true ->
            Val;
        false ->
            DefVal
    end.

if_val(Val, Val, DefVal) -> DefVal;
if_val(Val, _Val, _DefVal) -> Val.

if_undefined(undefined, Def) -> Def;
if_undefined(Val, _Def) -> Val.

if_true(true, V1, _V2) -> V1;
if_true(_Is, _V1, V2) -> V2.

if_true_int(?true, V1, _V2) -> V1;
if_true_int(?false, _V1, V2) -> V2.

if_true_run(Bool, {M, F, A}) -> if_true_run(Bool, {M, F, A}, ignore).

if_true_run(true, {M, F, A}, _Def) -> erlang:apply(M, F, A);
if_true_run(_, _MFA, Def) -> Def.


%% @spec apply_begin(Key) -> void()
%% @doc 开启缓冲调用
apply_begin(Key) ->
    case get(Key) of
        undefined -> put(Key, []);
        Buffer -> put(Key, do_apply_begin(Buffer))    %%嵌套
    end.

%% 判断是否有子节点
has_child([P, C]) when is_list(P), is_list(C) ->
    true;
has_child(_) ->
    false.

%% 加一层
do_apply_begin(P) -> [P, []].

%% @spec apply(Key, M, F, A) -> void()
%% @doc 调用函数
apply(Key, M, F, A) ->
    case get(Key) of
        undefined -> apply(M, F, A);
        Buffer -> put(Key, do_apply(Buffer, {M, F, A}))
    end.


%% 将MFA放到相应的层
do_apply(P, MFA) ->
    case has_child(P) of
        true ->
            [P2, C2] = P,
            [P2, do_apply(C2, MFA)];
        false ->
            [MFA | P]
    end.

%% @spec apply_clean(Key) -> void()
%% @doc 清除缓冲调用
apply_clean(Key) ->
    case get(Key) of
        undefined -> io:format("error: apply_clean ~w~n", [Key]);
        Buffer ->
            MewBuffer = do_apply_clean(Buffer),
            put(Key, MewBuffer),
            ok
    end.

%% @spec apply_clean_all(Key) -> void()
%% @doc 完整清除缓冲
apply_clean_all(Key) ->
    erase(Key).

%% 剥掉一层
do_apply_clean(P) ->
    case has_child(P) of
        true ->
            [C2, _P2] = P,
            C2;
        false ->
            undefined
    end.

%% @spec apply_commit(Key) -> void()
%% @doc 提交缓冲调用
apply_commit(Key) ->
    case get(Key) of
        undefined -> io:format("error: apply_commit ~w~n", [Key]);
        Buffer ->
            %%?INFO("buff: ~p ", [Buffer]),
            MewBuffer = do_apply_commit(Buffer),
            put(Key, MewBuffer),
            ok
    end.

apply_commit_f1([]) -> ok;
apply_commit_f1([{M, F, A} | T]) ->
    case catch apply(M, F, A) of
        {'EXIT', Reason} -> ?ERR("~w", [Reason]);
        _ -> apply_commit_f1(T)
    end.

%% 合并一层
do_apply_commit(P) ->
    case has_child(P) of
        true ->
            [C2, P2] = P,
            apply_commit_f1(lists:reverse(P2)),
            C2;
        false ->
            apply_commit_f1(lists:reverse(P)),
            undefined
    end.

%% @spec pages(PageSize, PageNum, Datas)-> {NewPageNum, MaxPageNum, Page}
%% PageSize = PageNum = NewPageNum = MaxPageNum = integer()
%% PageSize 每页的大小  PageNum 请求页号  Datas数据列表 NewPageNum 返回页号  MaxPageNum 返回最大页号 Page 页内容
%% Datas = list()
%% @doc 分页
pages(_PageSize, _PageNum, []) ->
    {0, 0, []};
pages(PageSize, PageNum, Datas) ->
    MaxPageNum = util:ceil(length(Datas) / PageSize),
    PageNum1 =
    if
        PageNum > MaxPageNum orelse PageNum =< 0 ->
            MaxPageNum;
        true ->
            PageNum
    end,
    Start = (PageNum1 - 1) * PageSize + 1,
    Page = lists:sublist(Datas, Start, PageSize),
    {PageNum1, MaxPageNum, Page}.

%% @spec to_percentage(Float) -> Num2
%% Float=float()
%% Num = int()
%% @doc 小数转百分比
to_percentage(Float) ->
    erlang:round(Float * 10000) div 100.

%% @doc 多键排行
-spec keys_sort([pos_integer()], [tuple()]) -> [tuple()].
keys_sort([],TupleList) ->
    lists:reverse(TupleList);
keys_sort([{asc, H} | T], TupleList) -> %% 升序
    Fun = fun(E1, E2) -> element(H, E1) > element(H, E2) end,
    NewTupleList = lists:sort(Fun, TupleList),
    keys_sort(T,NewTupleList);
keys_sort([H|T], TupleList) ->
    NewTupleList = lists:keysort(H, TupleList),
    keys_sort(T,NewTupleList).

%% @spec term_to_string(Term::term()) -> list()
%% @doc term序列化，term转换为string格式
term_to_string(Term) -> io_lib:format("~w", [Term]).

%% @spec term_to_bitstring(Term::term()) -> bitstring()
%% term序列化，term转换为bitstring格式，e.g., [{a},1] => <<"[{a},1]">>
term_to_bitstring(Term) -> list_to_bitstring(term_to_string(Term)).

%% @doc term反序列化，string转换为term
-spec string_to_term(String) -> {error, Reason} | {ok, term()} when
    String :: undefined | string() | bitstring(),
    Reason :: term().
string_to_term(undefined) -> {ok, undefined};
string_to_term("undefined") -> {ok, undefined};
string_to_term(String) when is_bitstring(String) ->
    string_to_term(binary_to_list(String));
string_to_term(String) ->
    S = re:replace(String, "<[0-9]+\\.[0-9]+\\.[0-9]+>", "undefined", [{return, list}, global]),
    case erl_scan:string(S ++ ".") of
        {ok, Tokens, _} -> erl_parse:parse_term(Tokens);
        {error, Err, _} -> {error, Err}
    end.

%% @spec for(Begin::integer(), End::integer(), Fun::function()) -> ok
%% @doc 模拟for循环
for(End, End, Fun) ->
    Fun(End),
    ok;
for(Begin, End, Fun) when Begin < End ->
    Fun(Begin),
    for(Begin + 1, End, Fun).
%% @spec check_range(Val, Min, Max) -> number()
%% Val = number()
%% Min = number()
%% Max = number()
%% @doc 取值范围限制
check_range(Val, Min, Max) ->
    if
        Val > Max -> Max;
        Val < Min -> Min;
        true -> Val
    end.

%% @spec permillage_correct(Val, Permillage) -> number()
%% Val = number()
%% Permillage = number()
%% @doc 千分比修正
permillage_correct(Val, Permillage) ->
    uint(Val * Permillage / 1000).

%% @spec is_same_pos(X,TX) -> true|false
%% @doc 两位置是否一致
is_same_pos(X, TX) ->
    erlang:abs(X - TX) =< 3.

%% @spec to_atom(list()|atom()) -> atom()
%% @doc 转成atom
to_atom(Str) when is_atom(Str) -> Str;
to_atom(Str) when is_binary(Str) -> list_to_atom(binary_to_list(Str));
to_atom(Str) when is_list(Str) -> list_to_atom(Str).

%% @spec get_stacktrace() ->  [{Module, Function, Arity | Args, Location}]
%% @doc 返回调用的时候的调用栈
get_stacktrace() ->
    catch throw({hello}),
    erlang:get_stacktrace().

%% @spec print_stacktrace() ->  string()
%% @doc 返回调用的时候的调用栈,打印出来
print_stacktrace() ->
    ?INFO("~w", [get_stacktrace()]).

%% @doc 生成16位格式的md5值
-spec md5(iodata()) -> binary().
md5(Data) ->
    list_to_binary([io_lib:format("~2.16.0b",[N]) || N <- binary_to_list(erlang:md5(Data))]).

%% @doc 将任意类型的数据转成list()类型(主要用于控制台打印).
%% <div>注意:tuple类型有特殊处理</div>
-spec to_list(any()) -> list().
to_list(X) when is_integer(X)     -> integer_to_list(X);
to_list(X) when is_float(X)       -> float_to_list(X);
to_list(X) when is_atom(X)        -> atom_to_list(X);
to_list(X) when is_binary(X)      -> binary_to_list(X);
to_list(X) when is_pid(X)         -> pid_to_list(X);
to_list(X) when is_function(X)    -> erlang:fun_to_list(X);
to_list(X) when is_port(X)        -> erlang:port_to_list(X);
to_list(X) when is_tuple(X)       -> to_string(X);
to_list(X) when is_list(X)        -> X.

%% @doc 将Val值转换为binary格式（8位二进制）
%% @todo 貌似没有什么用，考虑删除掉
-spec to_binary(integer()) -> binary().
to_binary(Val) when is_integer(Val) -> list_to_binary(integer_to_list(Val));
to_binary(Val) when is_float(Val) -> list_to_binary(float_to_list(Val));
%% to_binary(Val) when is_list(Val) -> list_to_binary(Val);
to_binary(Val) when is_list(Val) -> unicode:characters_to_binary(Val);
to_binary(Val) when is_binary(Val) -> Val;
to_binary(Val) when is_atom(Val) -> to_binary(atom_to_list(Val));
to_binary(_Val) -> <<>>.

%% @doc 将任意类型的数据转成string()类型
-spec to_string(any()) -> string().
to_string(X) -> lists:flatten(io_lib:format("~w", [X])).

%% @doc 读取文件，并将内容转成term()
-spec load(string()) ->
    {ok, undefined} | {ok, term()} | {error, term()}.
load(File) ->
    case file:consult(File) of
        {error, Reason} -> {error, Reason};
        {ok, []} -> {ok, []};
        {ok, [Term]} -> {ok, Term}
    end.

%% @doc 将一个term()写入文件
-spec save(string(), term()) -> ok | {error, term()}.
save(File, Term) ->
    case file:open(File, [write]) of
        {error, Reason} -> {error, Reason};
        {ok, F} ->
            io:format(F, "~p.", [Term]),
            file:close(F),
            ok
    end.

%% @doc 替换模板变量
-spec template(string(), [{atom(), string()}]) -> string() | {error, term()}.
template(File, Vars) ->
    case file:read_file(File) of
        {error, Reason} -> {error, Reason};
        {ok, Content} ->
            V = [{lists:concat(["{{", K, "}}"]), to_list(V)} || {K, V} <- Vars],
            template_replace(bitstring_to_list(Content), V)
    end.
template_replace(Text, []) -> Text;
template_replace(Text, [{K, V} | L]) ->
    %% 用re:replace性能差到不能看...
    %% T = re:replace(Text, K, V, [caseless, global]),
    T = replace(Text, K, V),
    template_replace(T, L).

%% @doc 替换字符串
%% @todo 有必要再优化下性能
-spec replace(string(), string(), string()) -> string().
replace([], _Search, _Replace) -> "";
replace(Str, Search, Replace) ->
    replace(Str, Search, Replace, length(Search), []).
replace(Str, Search, Replace, Len, Rtn) ->
    case string:str(Str, Search) of
        0 -> Rtn ++ Str;
        P ->
            S = string:substr(Str, 1, P - 1) ++ Replace,
            replace(string:substr(Str, P + Len), Search, Replace, Len, Rtn ++ S)
    end.

%% @doc 在控制台显示带中文的字符串
-spec cn(String) -> ok when
    String :: bitstring() | string().
cn(String) ->
    cn(String, []).

%% @doc 在控制台显示带中文的字符串
%% <ul>
%% <li>F: 待显示的中文字符串（可带格式化参数）</li>
%% <li>A: 格式化参数</li>
%% </ul>
-spec cn(F, A) -> ok when
    F :: string() | bitstring(),
    A :: [term()].
cn(F, A) ->
    io:format(unicode:characters_to_list(F), A).

%% @doc 返回格式化的二进制字符串
%% <ul>
%% <li>String: 待格式化的二进制字符串</li>
%% <li>Args: 格式化参数，跟{@link io_lib:format/3}相同</li>
%% </ul>
-spec fbin(bitstring() | string(), list()) -> binary().
fbin(String, Args) when is_bitstring(String) ->
    fbin(unicode:characters_to_list(String), Args);
fbin(String, Args) ->
    unicode:characters_to_binary(io_lib:format(String, Args)).

%% @doc 组装list
flist(Data) ->
    flist(Data, []).
flist(Data, Args) ->
    lists:flatten(io_lib:format(Data, Args)).

%% @doc 批量处理 不保证顺序
-spec multi_exec(list(), Fun::function(), ProcNum::pos_integer()) -> [Ret::any()].
multi_exec(List, Fun, ProcNum) ->
    multi_exec(List, Fun, ProcNum, undefined).
multi_exec(List, Fun, ProcNum, RetFun) ->
    multi_exec(0, ProcNum, 1, List, Fun, RetFun, []).
multi_exec(0, _ProcNum, _Num, [], _Fun, _RetFun, RetList) ->
    RetList;
multi_exec(N, 1, Num, [I | List], Fun, RetFun, RetList) ->
    Ret = Fun(Num, I),
    multi_exec(N, 1, Num + 1, List, Fun, RetFun, do_exce_ret(Ret, RetFun, RetList));
multi_exec(N, ProcNum, Num, [I | List], Fun, RetFun, RetList) when N < ProcNum ->
    Pid = self(),
    spawn(fun() -> Pid ! {self(), Pid, catch Fun(Num, I)} end),
    multi_exec(N + 1, ProcNum, Num + 1, List, Fun, RetFun, RetList);
multi_exec(N, ProcNum, Num, List, Fun, RetFun, RetList) ->
    Pid = self(),
    receive
        {_FromPid, Pid, Ret} ->
            multi_exec(N - 1, ProcNum, Num, List, Fun, RetFun, do_exce_ret(Ret, RetFun, RetList))
    end.

%% @doc 批量处理 保证顺序
-spec sync_multi_exec(list(), Fun::function(), ProcNum::pos_integer()) -> [Ret::any()].
sync_multi_exec(List, Fun, ProcNum) ->
    sync_multi_exec(List, Fun, ProcNum, undefined).
sync_multi_exec(List, Fun, ProcNum, RetFun) ->
    sync_multi_exec(0, queue:new(), ProcNum, 1, List, Fun, RetFun, []).
sync_multi_exec(0, _Queue, _ProcNum, _Num, [], _Fun, _RetFun, RetList) ->
    RetList;
sync_multi_exec(N, Queue, 1, Num, [I | List], Fun, RetFun, RetList) ->
    Ret = Fun(Num, I),
    sync_multi_exec(N, Queue, 1, Num + 1, List, Fun, RetFun, do_exce_ret(Ret, RetFun, RetList));
sync_multi_exec(N, Queue, ProcNum, Num, [I | List], Fun, RetFun, RetList) when N < ProcNum ->
    Pid = self(),
    P = spawn(fun() -> Pid ! {self(), Pid, catch Fun(Num, I)} end),
    sync_multi_exec(N + 1, queue:in(P, Queue), ProcNum, Num + 1, List, Fun, RetFun, RetList);
sync_multi_exec(N, Queue, ProcNum, Num, List, Fun, RetFun, RetList) ->
    Pid = self(),
    {{value, FromPid}, NewQueue} = queue:out(Queue),
    receive
        {FromPid, Pid, Ret} -> %% 先执行的先接收
            sync_multi_exec(N - 1, NewQueue, ProcNum, Num, List, Fun, RetFun, do_exce_ret(Ret, RetFun, RetList))
    end.
do_exce_ret(false, _RetFun, RetList) -> RetList;
do_exce_ret(error, _RetFun, RetList) -> RetList;
do_exce_ret(skip, _RetFun, RetList) -> RetList;
do_exce_ret(Ret, undefined, RetList) -> [Ret | RetList];
do_exce_ret(Ret, RetFun, RetList) ->
    case RetFun(Ret) of
        false -> RetList;
        {ok, NewRet} -> [NewRet | RetList];
        _ -> [Ret | RetList]
    end.

%% @doc 关闭dets，有错则打印
close_dets(Name) ->
    case catch dets:close(Name) of
        ok -> ok;
        _Err -> ?ERR("关闭dets[~w]失败:~w", [Name, _Err])
    end.

%% 洗牌，乱序
shuffle(L) when is_list(L) ->
    List1 = [{rand:uniform(), X} || X <- L],
    List2 = lists:keysort(1, List1),
    [E || {_, E} <- List2];
shuffle(L) ->
    ?ERR("洗牌，乱序错误，参数不是列表Args:~w", [L]),
    [].

atom_to_int(true) -> ?true;
atom_to_int(false) -> ?false.

int_to_atom(?true) -> true;
int_to_atom(?false) -> false.

%% @doc 查找一个方法来源模块
-spec fun_form_mod(function()) -> atom().
fun_form_mod(Fun) when is_function(Fun) ->
    case erlang:fun_info(Fun, module) of
        {module, Mod} -> Mod;
        _ -> undefined
    end;
fun_form_mod(_) ->
    undefined.

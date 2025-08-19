%%----------------------------------------------------
%% 剧情数据文件
%% @author liwl
%%----------------------------------------------------
-module(drama_data).
-export([
         list/0
        ,open_list/0
        ,get/1
        ,tri_guide_cond/1
        ,get_guide/1
        ,get_const/1
    ]
).

%% Headers
{{inc}}

list() -> [{{list}}].

%% 默认开启的触发器
open_list() ->
    [{{val_tuple_type}}].

%% 获取触发器
{{get}}
get(_Id) ->
    {error, not_exists}.

{{tri_guide_cond}}
tri_guide_cond(_) -> [].

{{get_guide}}
get_guide(_) -> [].

{{get_const}}
get_const(_) -> undefined.

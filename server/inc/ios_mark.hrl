%%%-------------------------------------------------------------------
%%% @author Administrator
%%% @copyright (C) 2020, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created : 28. 3月 2020 10:34 linguohui<576623536@qq.com>
%%%-------------------------------------------------------------------
-define(ios_mark_ver, 1).       %%ios评分系统版本号

%%ios评分系统的数据结构
-record(m_ios_mark, {
    %%版本号
    ver = ?ios_mark_ver         ::pos_integer()
    %%任务列表 #quest{}
    ,quest_list = []            ::list()
}).

%%ios评分配置数据结构
-record(ios_mark_data, {
    %% ID
    id = 0                           ::non_neg_integer()
    %% 任务类型
    ,quest_type = 0                  ::pos_integer()
    %% 进度值
    ,progress = []                   :: list()

}).